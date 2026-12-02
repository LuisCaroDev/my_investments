import 'dart:typed_data';

import 'package:capitalflow/accounts/domain/entities/financial_account.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';
import 'package:capitalflow/planning/domain/entities/activity.dart';
import 'package:capitalflow/planning/domain/entities/operational_task.dart';
import 'package:capitalflow/planning/domain/entities/project.dart';

sealed class ReceiptImportState {
  const ReceiptImportState();
}

class ReceiptImportLoading extends ReceiptImportState {
  const ReceiptImportLoading();
}

class ReceiptImportError extends ReceiptImportState {
  final String message;

  const ReceiptImportError({required this.message});
}

class ReceiptImportLoaded extends ReceiptImportState {
  final Uint8List imageBytes;
  final ReceiptDraft draft;
  final List<FinancialAccount> accounts;
  final List<Project> projects;
  final List<Activity> activities;
  final List<OperationalTask> operationalTasks;
  final String? selectedAccountId;
  final String? selectedProjectId;
  final String? selectedActivityId;
  final String? selectedOperationalTaskId;
  final bool isSaving;

  const ReceiptImportLoaded({
    required this.imageBytes,
    required this.draft,
    required this.accounts,
    required this.projects,
    required this.activities,
    required this.operationalTasks,
    required this.selectedAccountId,
    required this.selectedProjectId,
    required this.selectedActivityId,
    required this.selectedOperationalTaskId,
    this.isSaving = false,
  });

  List<Activity> get availableActivities {
    if (selectedProjectId == null) {
      return const [];
    }
    return activities
        .where((activity) => activity.projectId == selectedProjectId)
        .toList();
  }

  List<OperationalTask> get availableOperationalTasks {
    if (selectedProjectId == null) {
      return const [];
    }
    return operationalTasks.where((task) {
      if (selectedActivityId != null) {
        return task.activityId == selectedActivityId ||
            (task.projectId == selectedProjectId && task.activityId == null);
      }
      return task.projectId == selectedProjectId && task.activityId == null;
    }).toList();
  }

  ReceiptImportLoaded copyWith({
    Uint8List? imageBytes,
    ReceiptDraft? draft,
    List<FinancialAccount>? accounts,
    List<Project>? projects,
    List<Activity>? activities,
    List<OperationalTask>? operationalTasks,
    Object? selectedAccountId = _sentinel,
    Object? selectedProjectId = _sentinel,
    Object? selectedActivityId = _sentinel,
    Object? selectedOperationalTaskId = _sentinel,
    bool? isSaving,
  }) {
    return ReceiptImportLoaded(
      imageBytes: imageBytes ?? this.imageBytes,
      draft: draft ?? this.draft,
      accounts: accounts ?? this.accounts,
      projects: projects ?? this.projects,
      activities: activities ?? this.activities,
      operationalTasks: operationalTasks ?? this.operationalTasks,
      selectedAccountId: selectedAccountId == _sentinel
          ? this.selectedAccountId
          : selectedAccountId as String?,
      selectedProjectId: selectedProjectId == _sentinel
          ? this.selectedProjectId
          : selectedProjectId as String?,
      selectedActivityId: selectedActivityId == _sentinel
          ? this.selectedActivityId
          : selectedActivityId as String?,
      selectedOperationalTaskId: selectedOperationalTaskId == _sentinel
          ? this.selectedOperationalTaskId
          : selectedOperationalTaskId as String?,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

const _sentinel = Object();
