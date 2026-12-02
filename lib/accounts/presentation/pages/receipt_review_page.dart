import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:capitalflow/accounts/data/repositories/accounts_repository.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_draft.dart';
import 'package:capitalflow/accounts/domain/entities/receipt_import_payload.dart';
import 'package:capitalflow/accounts/presentation/bloc/receipt_import_cubit.dart';
import 'package:capitalflow/accounts/presentation/bloc/receipt_import_state.dart';
import 'package:capitalflow/core/router/app_router.dart';
import 'package:capitalflow/core/utils/money.dart';
import 'package:capitalflow/l10n/app_localizations.dart';
import 'package:capitalflow/planning/data/repositories/activity_repository.dart';
import 'package:capitalflow/planning/data/repositories/operational_task_repository.dart';
import 'package:capitalflow/planning/data/repositories/project_repository.dart';

class ReceiptReviewPage extends StatelessWidget {
  static const route = '/receipt-review';

  final ReceiptImportPayload payload;

  const ReceiptReviewPage({super.key, required this.payload});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ReceiptImportCubit(
        payload: payload,
        accountsRepository: context.read<AccountsRepository>(),
        projectRepository: context.read<ProjectRepository>(),
        activityRepository: context.read<ActivityRepository>(),
        operationalTaskRepository: context.read<OperationalTaskRepository>(),
      )..load(),
      child: const _ReceiptReviewView(),
    );
  }
}

class _ReceiptReviewView extends StatefulWidget {
  const _ReceiptReviewView();

  @override
  State<_ReceiptReviewView> createState() => _ReceiptReviewViewState();
}

class _ReceiptReviewViewState extends State<_ReceiptReviewView> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime? _selectedDate;
  bool _seededFromState = false;

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _seedFromLoadedState(ReceiptImportLoaded state) {
    if (_seededFromState) return;
    if (state.draft.amountCents != null) {
      _amountController.text = formatCentsForInput(state.draft.amountCents!);
    }
    _descriptionController.text = state.draft.suggestedDescription ?? '';
    _selectedDate = state.draft.date;
    _seededFromState = true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      headers: [
        AppBar(title: Text(l10n.receipt_review_title)),
        Divider(height: 1),
      ],
      child: BlocConsumer<ReceiptImportCubit, ReceiptImportState>(
        listener: (context, state) {
          if (state is ReceiptImportLoaded) {
            _seedFromLoadedState(state);
          }
        },
        builder: (context, state) {
          return switch (state) {
            ReceiptImportLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            ReceiptImportError(message: final message) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(RadixIcons.exclamationTriangle, size: 28),
                    const Gap(12),
                    Text(l10n.receipt_review_error_title).semiBold,
                    const Gap(8),
                    Text(message, textAlign: TextAlign.center).muted,
                  ],
                ),
              ),
            ),
            ReceiptImportLoaded() => _buildLoaded(context, state, l10n),
          };
        },
      ),
    );
  }

  Widget _buildLoaded(
    BuildContext context,
    ReceiptImportLoaded state,
    AppLocalizations l10n,
  ) {
    final cubit = context.read<ReceiptImportCubit>();
    final selectedProject = state.selectedProjectId != null
        ? state.projects
              .where((p) => p.id == state.selectedProjectId)
              .firstOrNull
        : null;
    final selectedActivity = state.selectedActivityId != null
        ? state.availableActivities
              .where((a) => a.id == state.selectedActivityId)
              .firstOrNull
        : null;
    final selectedTask = state.selectedOperationalTaskId != null
        ? state.availableOperationalTasks
              .where((task) => task.id == state.selectedOperationalTaskId)
              .firstOrNull
        : null;
    final selectedAccount = state.selectedAccountId != null
        ? state.accounts
              .where((a) => a.id == state.selectedAccountId)
              .firstOrNull
        : null;

    return SingleChildScrollView(
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(16),
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  state.imageBytes,
                  fit: BoxFit.cover,
                  height: 240,
                ),
              ),
              const Gap(16),
              Text(l10n.receipt_review_detected_title).semiBold,
              const Gap(8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlineButton(
                  onPressed: state.draft.rawText.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: state.draft.rawText),
                          );
                          if (!context.mounted) return;
                          showToast(
                            context: context,
                            builder: (context, overlay) {
                              return SurfaceCard(
                                child: Basic(
                                  title: Text(l10n.import_export_copy_button),
                                  content: Text(l10n.receipt_review_raw_copied),
                                ),
                              );
                            },
                          );
                        },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(RadixIcons.copy, size: 14),
                      const Gap(8),
                      Text(l10n.import_export_copy_button),
                    ],
                  ),
                ),
              ),
              const Gap(8),
              if (state.draft.source != ReceiptSource.unknown) ...[
                Text(
                  '${l10n.receipt_review_source_label}: ${_sourceLabel(state.draft.source, l10n)}',
                ).small.medium,
                const Gap(8),
              ],
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.border,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.draft.rawText.isEmpty
                          ? l10n.receipt_review_no_ocr_text
                          : state.draft.rawText,
                    ).small,
                  ],
                ),
              ),
              const Gap(16),
              Text(l10n.dialog_tx_amount_label).small.medium,
              const Gap(4),
              TextField(
                controller: _amountController,
                placeholder: const Text('0.00'),
                keyboardType: TextInputType.number,
              ),
              const Gap(12),
              Text(l10n.dialog_tx_date_label).small.medium,
              const Gap(4),
              DatePicker(
                value: _selectedDate,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedDate = value);
                  }
                },
                mode: PromptMode.dialog,
              ),
              const Gap(12),
              Text(l10n.dialog_tx_account_select).small.medium,
              const Gap(4),
              _SelectorButton(
                label:
                    selectedAccount?.name ?? l10n.receipt_review_select_account,
                onPressed: state.accounts.isEmpty
                    ? null
                    : () => _showAccountPicker(context, state),
              ),
              const Gap(12),
              Text(l10n.receipt_review_project_label).small.medium,
              const Gap(4),
              _SelectorButton(
                label:
                    selectedProject?.name ?? l10n.receipt_review_select_project,
                onPressed: state.projects.isEmpty
                    ? null
                    : () => _showProjectPicker(context, state),
              ),
              const Gap(12),
              Text(l10n.receipt_review_activity_label).small.medium,
              const Gap(4),
              _SelectorButton(
                label:
                    selectedActivity?.name ??
                    l10n.receipt_review_activity_optional,
                onPressed: selectedProject == null
                    ? null
                    : () => _showActivityPicker(context, state),
              ),
              const Gap(12),
              Text(l10n.dialog_tx_category_label).small.medium,
              const Gap(4),
              _SelectorButton(
                label:
                    selectedTask?.name ?? l10n.receipt_review_category_optional,
                onPressed: selectedProject == null
                    ? null
                    : () => _showTaskPicker(context, state),
              ),
              const Gap(12),
              Text(l10n.common_description_label).small.medium,
              const Gap(4),
              TextField(
                controller: _descriptionController,
                placeholder: Text(l10n.dialog_tx_description_placeholder),
                maxLines: 5,
              ),
              const Gap(20),
              Row(
                children: [
                  Expanded(
                    child: OutlineButton(
                      onPressed: () => context.popRoute(),
                      child: Text(l10n.common_cancel),
                    ),
                  ),
                  const Gap(12),
                  Expanded(
                    child: PrimaryButton(
                      onPressed: state.isSaving
                          ? null
                          : () async {
                              final success = await cubit.saveTransaction(
                                amountInput: _amountController.text,
                                date: _selectedDate,
                                description: _descriptionController.text,
                              );
                              if (!context.mounted || !success) {
                                return;
                              }
                              context.popRoute();
                            },
                      child: Text(
                        state.isSaving ? l10n.common_save : l10n.common_add,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sourceLabel(ReceiptSource source, AppLocalizations l10n) {
    return switch (source) {
      ReceiptSource.yape => l10n.receipt_review_source_yape,
      ReceiptSource.bcp => l10n.receipt_review_source_bcp,
      ReceiptSource.falabella => l10n.receipt_review_source_falabella,
      ReceiptSource.unknown => l10n.receipt_review_source_unknown,
    };
  }

  Future<void> _showAccountPicker(
    BuildContext context,
    ReceiptImportLoaded state,
  ) async {
    final cubit = context.read<ReceiptImportCubit>();
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.dialog_tx_account_select),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...state.accounts.map(
                (account) => GhostButton(
                  onPressed: () {
                    cubit.selectAccount(account.id);
                    Navigator.of(dialogContext).pop();
                  },
                  child: Row(
                    children: [
                      Expanded(child: Text(account.name)),
                      if (state.selectedAccountId == account.id)
                        const Icon(RadixIcons.check, size: 14),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showProjectPicker(
    BuildContext context,
    ReceiptImportLoaded state,
  ) async {
    final cubit = context.read<ReceiptImportCubit>();
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.receipt_review_project_label),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...state.projects.map(
                (project) => GhostButton(
                  onPressed: () {
                    cubit.selectProject(project.id);
                    Navigator.of(dialogContext).pop();
                  },
                  child: Row(
                    children: [
                      Expanded(child: Text(project.name)),
                      if (state.selectedProjectId == project.id)
                        const Icon(RadixIcons.check, size: 14),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showActivityPicker(
    BuildContext context,
    ReceiptImportLoaded state,
  ) async {
    final cubit = context.read<ReceiptImportCubit>();
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.receipt_review_activity_label),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GhostButton(
                onPressed: () {
                  cubit.selectActivity(null);
                  Navigator.of(dialogContext).pop();
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.receipt_review_activity_optional),
                    ),
                    if (state.selectedActivityId == null)
                      const Icon(RadixIcons.check, size: 14),
                  ],
                ),
              ),
              ...state.availableActivities.map(
                (activity) => GhostButton(
                  onPressed: () {
                    cubit.selectActivity(activity.id);
                    Navigator.of(dialogContext).pop();
                  },
                  child: Row(
                    children: [
                      Expanded(child: Text(activity.name)),
                      if (state.selectedActivityId == activity.id)
                        const Icon(RadixIcons.check, size: 14),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTaskPicker(
    BuildContext context,
    ReceiptImportLoaded state,
  ) async {
    final cubit = context.read<ReceiptImportCubit>();
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.dialog_tx_category_label),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GhostButton(
                onPressed: () {
                  cubit.selectOperationalTask(null);
                  Navigator.of(dialogContext).pop();
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.receipt_review_category_optional),
                    ),
                    if (state.selectedOperationalTaskId == null)
                      const Icon(RadixIcons.check, size: 14),
                  ],
                ),
              ),
              ...state.availableOperationalTasks.map(
                (task) => GhostButton(
                  onPressed: () {
                    cubit.selectOperationalTask(task.id);
                    Navigator.of(dialogContext).pop();
                  },
                  child: Row(
                    children: [
                      Expanded(child: Text(task.name)),
                      if (state.selectedOperationalTaskId == task.id)
                        const Icon(RadixIcons.check, size: 14),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectorButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _SelectorButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlineButton(
      onPressed: onPressed,
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const Icon(RadixIcons.chevronDown, size: 14),
        ],
      ),
    );
  }
}
