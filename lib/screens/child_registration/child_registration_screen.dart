import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:autism_care_app/core/l10n/app_localizations.dart';

import '../../state/app_state.dart';
import '../../services/service_error.dart';

import 'package:flutter/material.dart';

import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../widgets/profile_photo_editor.dart';
import '../../services/local_child_photos.dart';

import '../../core/constants/app_strings.dart';
import '../../models/child_profile.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';

class ChildRegistrationScreen extends StatefulWidget {
  const ChildRegistrationScreen({super.key, this.editing, this.photoPicker});
  final ChildProfile? editing;
  final ProfilePhotoPicker? photoPicker;
  @override
  State<ChildRegistrationScreen> createState() =>
      _ChildRegistrationScreenState();
}

class _ChildRegistrationScreenState extends State<ChildRegistrationScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      dobText = TextEditingController(),
      medical = TextEditingController();
  DateTime? dob;
  ChildGender? gender;
  HistoryAnswer? family, diagnosis;
  ChildLanguage? language;
  int step = 0;
  bool busy = false;
  String? error;
  String? childId;
  Uint8List? profilePhoto;
  String? formOwner;
  bool photoTouched = false, photoLoading = false, photoLoaded = false;
  @override
  void initState() {
    super.initState();
    final child = widget.editing;
    if (child != null) {
      name.text = child.fullName;
      dob = child.dateOfBirth;
      gender = child.gender;
      childId = child.id;
      family = child.familyHistory;
      diagnosis = child.previousDiagnosis;
      language = child.primaryLanguage;
      medical.text = child.medicalConditions;
    }
  }

  Future<void> loadPhoto() async {
    final app = AppScope.of(context), child = widget.editing!;
    photoLoading = true;
    try {
      final bytes = await app.photos
          .read(child.parentId, child.id)
          .timeout(const Duration(seconds: 8));
      if (mounted && app.user?.uid == formOwner && !photoTouched) {
        setState(() => profilePhoto = bytes);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Unable to load the current photo. Unchanged photos are preserved.',
        );
      }
    } finally {
      if (mounted) setState(() => photoLoading = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    formOwner ??= AppScope.of(context).user?.uid;
    if (widget.editing != null && !photoLoaded) {
      photoLoaded = true;
      loadPhoto();
    }
    if (formOwner != AppScope.of(context).user?.uid) profilePhoto = null;
    if (dob != null) {
      dobText.text = DateFormat.yMMMd(
        Localizations.localeOf(context).toString(),
      ).format(dob!);
    }
  }

  final createdAt = DateTime.now();
  @override
  void dispose() {
    name.dispose();
    dobText.dispose();
    medical.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final firstDate = ChildProfile.earliestEligibleBirthDate(now);
    final lastDate = ChildProfile.latestEligibleBirthDate(now);
    final current = dob;
    final selected = await showDatePicker(
      context: context,
      initialDate:
          current != null &&
              !current.isBefore(firstDate) &&
              !current.isAfter(lastDate)
          ? current
          : DateTime(now.year - 3, now.month, now.day),
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: context.tr('Child’s date of birth'),
    );
    if (selected != null && mounted) {
      setState(() {
        dob = selected;
        dobText.text = DateFormat.yMMMd(
          Localizations.localeOf(context).toString(),
        ).format(selected);
      });
    }
  }

  Future<void> submit() async {
    if (formOwner != AppScope.of(context).user?.uid) return;
    if (busy || !form.currentState!.validate()) return;
    if (step == 0 && widget.editing == null) {
      setState(() => step = 1);
      return;
    }
    if (!ChildProfile.isEligible(dob!, DateTime.now())) {
      setState(() => step = 0);
      return;
    }
    final child = ChildProfile(
      id: childId ??= AppScope.of(context).store.newId(),
      createdAt: widget.editing?.createdAt ?? createdAt,
      parentId: widget.editing?.parentId ?? '',
      fullName: name.text.trim(),
      dateOfBirth: dob!,
      gender: gender!,
      familyHistory: family!,
      previousDiagnosis: diagnosis!,
      primaryLanguage: language!,
      medicalConditions: medical.text.trim(),
    );
    setState(() {
      busy = true;
      error = null;
    });
    var detailsSaved = false;
    try {
      final app = AppScope.of(context);
      final owner = app.user!.uid;
      if (widget.editing == null) {
        await app.addChild(child);
      } else {
        await app.updateChild(child);
      }
      if (!mounted || app.user?.uid != owner) return;
      detailsSaved = true;
      if ((widget.editing == null ? profilePhoto != null : photoTouched) &&
          app.user?.uid == owner) {
        await app.photos.save(owner, child.id, profilePhoto);
      }
      if (mounted && app.user?.uid == owner) Navigator.pop(context, child);
    } catch (failure, stack) {
      debugPrint('[child] Profile operation failed (${failure.runtimeType})');
      debugPrintStack(stackTrace: stack, maxFrames: 5);
      if (mounted) {
        setState(
          () => error = detailsSaved
              ? 'Child details saved. The photo could not be saved. Please try again.'
              : serviceError(failure),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget choice<T extends Enum>(
    String label,
    List<T> values,
    T? selected,
    ValueChanged<T?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: DropdownButtonFormField<T>(
      key: ValueKey(label),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: context.tr(label),
        errorMaxLines: 3,
      ),
      items: values
          .map(
            (v) => DropdownMenuItem(
              value: v,
              child: AppText(v.name[0].toUpperCase() + v.name.substring(1)),
            ),
          )
          .toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? 'Please select an option.' : null,
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && step == 0,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !busy) setState(() => step = 0);
    },
    child: Scaffold(
      appBar: AppBar(
        title: AppText(
          widget.editing == null ? 'Register your child' : 'Edit Child',
        ),
        leading: BackButton(
          onPressed: busy
              ? null
              : () {
                  if (step == 1) {
                    setState(() => step = 0);
                  } else {
                    Navigator.pop(context);
                  }
                },
        ),
      ),
      body: SafeArea(
        child: ScreenContent(
          children: [
            if (widget.editing == null)
              AppText(
                'Step ${step + 1} of 2 • ${step == 0 ? 'Child details' : 'Health & background'}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            const SizedBox(height: 12),
            if (widget.editing == null)
              LinearProgressIndicator(
                value: (step + 1) / 2,
                semanticsLabel: 'Registration step ${step + 1} of 2',
              ),
            const SizedBox(height: 24),
            Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: step == 0
                    ? [
                        AppText(
                          widget.editing == null
                              ? 'Let’s get to know your child.'
                              : 'Update your child’s details.',
                        ),
                        const SizedBox(height: 20),
                        AppTextField(
                          controller: name,
                          label: 'Child Full Name',
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter your child’s full name.'
                              : null,
                        ),
                        AppTextField(
                          controller: dobText,
                          label: 'Date of Birth',
                          readOnly: true,
                          onTap: pickDate,
                          suffixIcon: IconButton(
                            tooltip: context.tr('Choose date of birth'),
                            onPressed: pickDate,
                            icon: const Icon(LucideIcons.calendarDays),
                          ),
                          validator: (_) => dob == null
                              ? 'Choose a date of birth.'
                              : !ChildProfile.isEligible(dob!, DateTime.now())
                              ? AppStrings.ageError
                              : null,
                        ),
                        if (dob != null) ...[
                          AppText(ChildProfile.ageLabel(dob!, DateTime.now())),
                          const SizedBox(height: 20),
                        ],
                        choice(
                          'Gender',
                          ChildGender.values,
                          gender,
                          (v) => setState(() => gender = v),
                        ),
                        ProfilePhotoEditor(
                          picker: widget.photoPicker,
                          value: profilePhoto,
                          enabled: !busy && !photoLoading,
                          isAuthorized: () =>
                              formOwner != null &&
                              AppScope.of(context).user?.uid == formOwner,
                          onChanged: (value) => setState(() {
                            photoTouched = true;
                            profilePhoto = value;
                          }),
                        ),
                      ]
                    : [
                        choice(
                          'Family history of ASD',
                          HistoryAnswer.values,
                          family,
                          (v) => setState(() => family = v),
                        ),
                        choice(
                          'Previous ASD diagnosis',
                          HistoryAnswer.values,
                          diagnosis,
                          (v) => setState(() => diagnosis = v),
                        ),
                        choice(
                          'Primary language',
                          ChildLanguage.values,
                          language,
                          (v) => setState(() => language = v),
                        ),
                        AppTextField(
                          controller: medical,
                          label: 'Known medical conditions (optional)',
                          maxLines: 4,
                          maxLength: 300,
                          validator: (v) => (v?.length ?? 0) > 300
                              ? 'Use 300 characters or fewer.'
                              : null,
                        ),
                      ],
              ),
            ),
            const SizedBox(height: 24),
            if (error != null)
              InfoCard(title: 'Profile save not confirmed', message: error!),
            PrimaryButton(
              label: widget.editing != null
                  ? 'Save changes'
                  : step == 0
                  ? 'Continue'
                  : 'Submit',
              loading: busy,
              onPressed: submit,
            ),
            if (step == 1)
              TextButton(
                onPressed: busy ? null : () => setState(() => step = 0),
                child: const AppText('Back'),
              ),
            const SizedBox(height: 16),
            const AppText(
              'Your child profile is saved to your signed-in parent account.',
            ),
          ],
        ),
      ),
    ),
  );
}
