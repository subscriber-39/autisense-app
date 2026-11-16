"""Recover immutable client tables and export with official TensorFlow tooling.

Run with TensorFlow 2.18.0 / Python 3.11. All app activation is a separate gate.
This reads the invalid source FlatBuffers; it never patches/serializes them.
"""
import hashlib
import itertools
import json
import os
from pathlib import Path

os.environ.setdefault('TF_CPP_MIN_LOG_LEVEL', '2')
os.environ.setdefault('TF_ENABLE_ONEDNN_OPTS', '0')
import numpy as np
import tensorflow as tf
from tensorflow.lite.python import schema_py_generated as schema

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'model_sources/ensemble/client-originals'
OUT = ROOT / '.dart_tool/ensemble-rebuild/candidates'
HASHES = {
    'social': 'e4354f186d07a2ed010146083dfee96b635613c4620023eb189de50df8078331',
    'speech': 'a6d4bc85d4ed0b678adf74a805363b922dcf6712bfcd2423d3b47e1c08fb56e0',
    'cognitive': '728bac02e1815f2e3e0be95e9f7e00888a75c2f28a410fe865f02b5636c994d8',
    'motor': 'a752db6441c8b25a73db4b82f44fdeee6df24ac6161c422839ad95500ba9dabd',
}
LABELS = ['Low', 'Mild', 'Moderate', 'Severe']


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def options(op, cls):
    union = op.BuiltinOptions()
    require(union is not None, 'Missing operator options; mapping not proven')
    result = cls()
    result.Init(union.Bytes, union.Pos)
    return result


def recover(domain):
    filename = f'{domain}_rf_xgb_lr_ensemble.tflite'
    path = SOURCE / filename
    if not path.exists():
        data = (ROOT / 'assets/models/ensemble' / filename).read_bytes()
        require(sha(data) == HASHES[domain], 'Source hash mismatch')
        SOURCE.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    data = path.read_bytes()
    require(sha(data) == HASHES[domain], 'Immutable reference hash mismatch')
    model = schema.Model.GetRootAsModel(data, 0)
    require(model.Version() == 3 and model.SubgraphsLength() == 1, 'Unsupported graph')
    graph = model.Subgraphs(0)
    require(list(graph.InputsAsNumpy()) == [0] and list(graph.OutputsAsNumpy()) == [8], 'Unexpected IO')
    require(graph.TensorsLength() == 9 and graph.OperatorsLength() == 4, 'Unexpected topology')
    tensors = [graph.Tensors(i) for i in range(9)]
    expected = [
        ('questionnaire_answers', [1, 10], 0), ('index_weights', [1, 10], 0),
        ('index_bias', [1], 0), ('calculated_index_float', [1, 1], 0),
        ('calculated_index_int', [1, 1], 2), ('ensemble_probability_table', [1024, 4], 0),
        ('selected_probabilities_3d', [1, 1, 4], 0), ('output_shape', [2], 2),
        ('severity_probabilities', [1, 4], 0),
    ]
    for tensor, (name, shape, kind) in zip(tensors, expected):
        require(tensor.Name().decode() == name and list(tensor.ShapeAsNumpy()) == shape and tensor.Type() == kind, 'Unexpected tensor contract')
        require(not tensor.IsVariable(), 'Mutable source tensor')

    def constant(index, dtype):
        raw = model.Buffers(tensors[index].Buffer()).DataAsNumpy().tobytes()
        value = np.frombuffer(raw, dtype=dtype).reshape(expected[index][1])
        return value, raw

    weights, _ = constant(1, '<f4')
    bias, _ = constant(2, '<f4')
    table, table_bytes = constant(5, '<f4')
    output_shape, _ = constant(7, '<i4')
    require(list(output_shape) == [1, 4], 'Unexpected reshape constant')
    ops = [graph.Operators(i) for i in range(4)]
    expected_ops = [(9, [0, 1, 2], [3]), (53, [3], [4]), (36, [5, 4], [6]), (22, [6, 7], [8])]
    for op, (code, inputs, outputs) in zip(ops, expected_ops):
        require(model.OperatorCodes(op.OpcodeIndex()).BuiltinCode() == code and list(op.InputsAsNumpy()) == inputs and list(op.OutputsAsNumpy()) == outputs, 'Source mapping topology not proven')
    fc = options(ops[0], schema.FullyConnectedOptions)
    cast = options(ops[1], schema.CastOptions)
    gather = options(ops[2], schema.GatherOptions)
    require(fc.FusedActivationFunction() == 0 and fc.WeightsFormat() == 0 and not fc.KeepNumDims() and not fc.AsymmetricQuantizeInputs(), 'Unsupported index transform')
    require(cast.InDataType() == 0 and cast.OutDataType() == 2, 'Unsupported index cast')
    require(gather.Axis() == 0 and gather.BatchDims() == 0, 'Unsupported table lookup axis')
    require(float(bias[0]) == 0 and np.all(weights == weights.astype(np.int32)), 'Non-integral index transform')
    raw_cases = np.array(list(itertools.product([0., 1.], repeat=10)), dtype=np.float32)
    indices_float = raw_cases @ weights.T + bias
    require(np.all(indices_float == indices_float.astype(np.int32)), 'Index rounding would be ambiguous')
    indices = indices_float.astype(np.int32).ravel()
    require(sorted(indices.tolist()) == list(range(1024)), 'Mapping is not a bijection')
    require(np.isfinite(table).all() and np.all((table >= 0) & (table <= 1)), 'Invalid source probabilities')
    sum_error = float(np.max(np.abs(table.sum(axis=1, dtype=np.float64) - 1)))
    require(sum_error <= 1e-6, 'Source probability sums invalid')
    proof = {
        'sourceSha256': sha(data), 'sourceBytes': len(data), 'sourceTableShape': [1024, 4],
        'sourceTableSha256': sha(table_bytes), 'description': model.Description().decode(),
        'weightsQ1ToQ10': weights.ravel().astype(int).tolist(), 'bias': float(bias[0]),
        'graph': ['FULLY_CONNECTED(raw, weights, zero bias; no activation)', 'CAST float32 to int32', 'GATHER table axis=0, batch_dims=0', 'RESHAPE [1,4]'],
        'mappingProven': True, 'allRowsCoveredExactlyOnce': True,
        'sourceMaximumSumError': sum_error,
    }
    return weights.ravel(), table.copy(), raw_cases, indices, proof


def convert(weights, table):
    # Official converter preserves the named input and output graph tensors.
    graph = tf.Graph()
    with graph.as_default():
        answers = tf.compat.v1.placeholder(tf.float32, [1, 10], name='questionnaire_answers')
        index = tf.cast(tf.reduce_sum(answers * tf.constant(weights), axis=1), tf.int32)
        output = tf.gather(tf.constant(table), index, name='severity_probabilities')
    with tf.compat.v1.Session(graph=graph) as session:
        converter = tf.compat.v1.lite.TFLiteConverter.from_session(session, [answers], [output])
        converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
        converter.optimizations = []
        return converter.convert()


def main():
    recovered = {domain: recover(domain) for domain in HASHES}
    OUT.mkdir(parents=True, exist_ok=True)
    reports, references = {}, {}
    for domain, (weights, table, cases, indices, proof) in recovered.items():
        rebuilt = convert(weights, table)
        filename = f'{domain}_rf_xgb_lr_ensemble_v2.tflite'
        path = OUT / filename
        path.write_bytes(rebuilt)
        interpreter = tf.lite.Interpreter(model_path=str(path), num_threads=1)
        interpreter.allocate_tensors()
        inputs, outputs = interpreter.get_input_details(), interpreter.get_output_details()
        require(len(inputs) == len(outputs) == 1, 'IO count')
        require(list(inputs[0]['shape']) == [1, 10] and inputs[0]['dtype'] == np.float32, 'Input contract')
        require(list(outputs[0]['shape']) == [1, 4] and outputs[0]['dtype'] == np.float32, 'Output contract')
        require(inputs[0]['name'] == 'questionnaire_answers' and outputs[0]['name'] == 'severity_probabilities', 'IO name contract')
        max_diff, mismatches = 0., 0
        for raw, index in zip(cases, indices):
            interpreter.set_tensor(inputs[0]['index'], raw.reshape(1, 10))
            interpreter.invoke()
            actual = interpreter.get_tensor(outputs[0]['index'])[0]
            expected = table[index]
            require(np.isfinite(actual).all() and np.all((actual >= 0) & (actual <= 1)), 'Invalid output')
            diff = float(np.max(np.abs(actual.astype(np.float64) - expected.astype(np.float64))))
            max_diff = max(max_diff, diff)
            mismatches += int(np.argmax(actual) != np.argmax(expected))
        require(max_diff <= 1e-6 and mismatches == 0, 'Desktop source parity failed')
        reports[domain] = {**proof, 'rebuiltSha256': sha(rebuilt), 'rebuiltBytes': len(rebuilt),
            'input': {'name': inputs[0]['name'], 'shape': [1, 10], 'dtype': 'float32'},
            'output': {'name': outputs[0]['name'], 'shape': [1, 4], 'dtype': 'float32'},
            'executions': 1024, 'argmaxMismatches': mismatches, 'maximumProbabilityDifference': max_diff,
            'operators': [op['op_name'] for op in interpreter._get_ops_details()],
            'desktopPassed': True}
        references[domain] = {**proof, 'rebuiltSha256': sha(rebuilt), 'table': table.tolist()}
        del interpreter
        require(sha((SOURCE / f'{domain}_rf_xgb_lr_ensemble.tflite').read_bytes()) == HASHES[domain], 'Source changed')
        print(f'{domain}: 1024/1024; max difference={max_diff}; argmax mismatches={mismatches}', flush=True)
    report = {'tensorflowVersion': tf.__version__, 'numpyVersion': np.__version__, 'converter': 'tf.compat.v1.lite.TFLiteConverter.from_session; BUILTINS only; no optimization/quantization', 'domains': reports, 'applicationActivated': False}
    (OUT / 'desktop-parity.json').write_text(json.dumps(report, indent=2) + '\n')
    (OUT / 'source_tables.json').write_text(json.dumps({'classOrder': LABELS, 'domains': references}, separators=(',', ':')) + '\n')


if __name__ == '__main__':
    main()
