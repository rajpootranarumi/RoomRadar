import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/academic_controller.dart';
import '../../models/academic_record.dart';
import '../../utils/academic_types.dart';

class AcademicEditorView extends StatefulWidget {
  final AcademicController controller;
  final AcademicRecord? record;

  const AcademicEditorView({super.key, required this.controller, this.record});

  @override
  State<AcademicEditorView> createState() => _AcademicEditorViewState();
}

class _AcademicEditorViewState extends State<AcademicEditorView> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController titleController;
  late final TextEditingController courseController;
  late final TextEditingController detailsController;
  late final TextEditingController recipientController;

  late String selectedType;
  late DateTime eventAt;

  String? errorMessage;

  @override
  void initState() {
    super.initState();

    final record = widget.record;

    titleController = TextEditingController(text: record?.title ?? '');

    courseController = TextEditingController(text: record?.course ?? '');

    detailsController = TextEditingController(text: record?.details ?? '');

    recipientController = TextEditingController(
      text: record == null || record.audience == 'all' ? '' : record.audience,
    );

    selectedType = record?.type ?? 'assignment';

    eventAt = record?.eventAt.toLocal() ?? DateTime.now();
  }

  @override
  void dispose() {
    titleController.dispose();
    courseController.dispose();
    detailsController.dispose();
    recipientController.dispose();

    super.dispose();
  }

  // ==========================================
  // SELECT DATE AND TIME
  // ==========================================

  Future<void> chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: eventAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(eventAt),
    );

    if (time == null || !mounted) return;

    setState(() {
      eventAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  // ==========================================
  // SAVE RECORD
  // ==========================================

  Future<void> saveRecord() async {
    if (!formKey.currentState!.validate()) return;

    setState(() {
      errorMessage = null;
    });

    final error = await widget.controller.save(
      existing: widget.record,
      type: selectedType,
      title: titleController.text,
      course: courseController.text,
      details: detailsController.text,
      studentUid: recipientController.text,
      eventAt: eventAt,
    );

    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        errorMessage = error;
      });
    }
  }

  // ==========================================
  // REUSABLE INPUT FIELD
  // ==========================================

  Widget inputField(
    TextEditingController controller,
    String label,
    int maxLength, {
    int lines = 1,
    bool readOnly = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: TextFormField(
        controller: controller,
        maxLength: maxLength,
        maxLines: lines,
        readOnly: readOnly,

        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),

        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'This field is required.';
          }

          return null;
        },
      ),
    );
  }

  // ==========================================
  // MAIN INTERFACE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        title: Text(
          widget.record == null
              ? 'Publish Academic Update'
              : 'Edit Academic Update',
        ),

        backgroundColor: UiPalette.of(context).primary,
        foregroundColor: UiPalette.of(context).onPrimary,
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),

          child: Obx(() {
            final busy = widget.controller.isSaving.value;

            return Form(
              key: formKey,

              child: ListView(
                padding: const EdgeInsets.all(24),

                children: [
                  const Text(
                    'Academic Information',

                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 24),

                  DropdownButtonFormField<String>(
                    initialValue: selectedType,

                    decoration: const InputDecoration(
                      labelText: 'Record Type',
                      border: OutlineInputBorder(),
                    ),

                    items: AcademicTypes.labels.entries
                        .map(
                          (entry) => DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                        )
                        .toList(),

                    onChanged: busy || widget.record != null
                        ? null
                        : (value) {
                            if (value == null) return;

                            setState(() {
                              selectedType = value;
                            });
                          },
                  ),

                  const SizedBox(height: 20),

                  inputField(titleController, 'Title', 120, readOnly: busy),

                  inputField(
                    courseController,
                    'Course / Subject',
                    100,
                    readOnly: busy,
                  ),

                  // Private student records
                  if (AcademicTypes.isPrivate(selectedType)) ...[
                    inputField(
                      recipientController,
                      'Student Firebase UID',
                      128,

                      readOnly: busy || widget.record != null,
                    ),

                    const Text(
                      'This record will only be visible '
                      'to the selected student, its author '
                      'and administrators.',
                    ),

                    const SizedBox(height: 16),
                  ],

                  inputField(
                    detailsController,
                    'Details',
                    2000,
                    lines: 5,
                    readOnly: busy,
                  ),

                  OutlinedButton.icon(
                    onPressed: busy ? null : chooseDate,

                    icon: const Icon(Icons.calendar_month),

                    label: Text(
                      '${AcademicTypes.dateLabel(selectedType)}: '
                      '${AcademicTypes.formatDate(eventAt)}',
                    ),
                  ),

                  const SizedBox(height: 20),

                  if (errorMessage != null)
                    Text(
                      errorMessage!,

                      style: TextStyle(color: UiPalette.of(context).error),
                    ),

                  const SizedBox(height: 15),

                  SizedBox(
                    height: 50,

                    child: ElevatedButton(
                      onPressed: busy ? null : saveRecord,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: UiPalette.of(context).primary,

                        foregroundColor: UiPalette.of(context).onPrimary,
                      ),

                      child: busy
                          ? SizedBox(
                              height: 22,
                              width: 22,

                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: UiPalette.of(context).onPrimary,
                              ),
                            )
                          : Text(
                              widget.record == null
                                  ? 'Publish Record'
                                  : 'Update Record',
                            ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}
