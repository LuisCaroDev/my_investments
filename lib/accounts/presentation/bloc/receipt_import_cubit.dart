import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_ocr_native/flutter_ocr_native.dart';
import 'package:capitalflow/accounts/data/repositories/accounts_repository.dart';
import 'package:capitalflow/accounts/data/services/bcp_receipt_parser.dart';
import 'package:capitalflow/accounts/data/services/falabella_receipt_parser.dart';
import 'package:capitalflow/accounts/data/services/receipt_parser_resolver.dart';
import 'package:capitalflow/accounts/data/services/yape_receipt_parser.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_import_payload.dart';
import 'package:capitalflow/accounts/presentation/bloc/receipt_import_state.dart';
import 'package:capitalflow/core/domain/entities/transaction.dart';
import 'package:capitalflow/core/utils/money.dart';
import 'package:capitalflow/planning/data/repositories/activity_repository.dart';
import 'package:capitalflow/planning/data/repositories/operational_task_repository.dart';
import 'package:capitalflow/planning/data/repositories/project_repository.dart';

class ReceiptImportCubit extends Cubit<ReceiptImportState> {
  static final OcrReader _reader = OcrReader();

  final ReceiptImportPayload payload;
  final AccountsRepository _accountsRepository;
  final ProjectRepository _projectRepository;
  final ActivityRepository _activityRepository;
  final OperationalTaskRepository _operationalTaskRepository;
  final ReceiptParserResolver _parserResolver;

  ReceiptImportCubit({
    required this.payload,
    required AccountsRepository accountsRepository,
    required ProjectRepository projectRepository,
    required ActivityRepository activityRepository,
    required OperationalTaskRepository operationalTaskRepository,
    ReceiptParserResolver? parserResolver,
  }) : _accountsRepository = accountsRepository,
       _projectRepository = projectRepository,
       _activityRepository = activityRepository,
       _operationalTaskRepository = operationalTaskRepository,
       _parserResolver =
           parserResolver ??
           const ReceiptParserResolver(
             parsers: [
               YapeReceiptParser(),
               BcpTransferReceiptParser(),
               BcpOperationReceiptParser(),
               FalabellaTransactionReceiptParser(),
               FalabellaTransferReceiptParser(),
             ],
           ),
       super(const ReceiptImportLoading());

  Future<void> load() async {
    emit(const ReceiptImportLoading());
    try {
      final file = File(payload.path);
      if (!await file.exists()) {
        emit(const ReceiptImportError(message: 'Shared image not found.'));
        return;
      }

      final imageBytes = await file.readAsBytes();
      final result = await _reader.readFromBytes(imageBytes);
      final draft = _parserResolver.parse(result.text);
      final accounts = _accountsRepository.getAccounts();
      final projects = _projectRepository.getAllProjects();
      final activities = _activityRepository.getAllActivities();
      final operationalTasks = _operationalTaskRepository
          .getAllOperationalTasks();

      emit(
        ReceiptImportLoaded(
          imageBytes: imageBytes,
          draft: draft,
          accounts: accounts,
          projects: projects,
          activities: activities,
          operationalTasks: operationalTasks,
          selectedAccountId: accounts.isNotEmpty ? accounts.first.id : null,
          selectedProjectId: projects.length == 1 ? projects.first.id : null,
          selectedActivityId: null,
          selectedOperationalTaskId: null,
        ),
      );
    } catch (error) {
      emit(ReceiptImportError(message: error.toString()));
    }
  }

  void selectAccount(String? accountId) {
    final current = state;
    if (current is! ReceiptImportLoaded) return;
    emit(current.copyWith(selectedAccountId: accountId));
  }

  void selectProject(String? projectId) {
    final current = state;
    if (current is! ReceiptImportLoaded) return;
    emit(
      current.copyWith(
        selectedProjectId: projectId,
        selectedActivityId: null,
        selectedOperationalTaskId: null,
      ),
    );
  }

  void selectActivity(String? activityId) {
    final current = state;
    if (current is! ReceiptImportLoaded) return;
    emit(
      current.copyWith(
        selectedActivityId: activityId,
        selectedOperationalTaskId: null,
      ),
    );
  }

  void selectOperationalTask(String? operationalTaskId) {
    final current = state;
    if (current is! ReceiptImportLoaded) return;
    emit(current.copyWith(selectedOperationalTaskId: operationalTaskId));
  }

  Future<bool> saveTransaction({
    required String amountInput,
    required DateTime? date,
    required String description,
  }) async {
    final current = state;
    if (current is! ReceiptImportLoaded) return false;

    final amountCents = parseMoneyToCents(amountInput);
    if (amountCents == null ||
        amountCents <= 0 ||
        date == null ||
        current.selectedAccountId == null ||
        current.selectedProjectId == null) {
      return false;
    }

    emit(current.copyWith(isSaving: true));
    try {
      final transaction = Transaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        projectId: current.selectedProjectId!,
        activityId: current.selectedActivityId,
        operationalTaskId: current.selectedOperationalTaskId,
        accountId: current.selectedAccountId!,
        type: TransactionType.expense,
        amountCents: amountCents,
        date: date,
        description: description.trim().isEmpty ? null : description.trim(),
        createdAt: DateTime.now(),
      );
      await _accountsRepository.addTransaction(transaction);
      emit(current.copyWith(isSaving: false));
      return true;
    } catch (_) {
      emit(current.copyWith(isSaving: false));
      return false;
    }
  }
}
