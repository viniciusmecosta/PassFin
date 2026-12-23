import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:passfin/core/import_export/automatic_backup_service.dart';
import 'package:passfin/core/import_export/backup_crypto.dart';
import 'package:passfin/core/services/snackbar_service.dart';

import '../widgets/backup/automatic_backup_tab.dart';
import '../widgets/backup/manual_backup_tab.dart';
import '../widgets/backup/restore_backup_tab.dart';

class BackupRestoreScreen extends StatefulWidget {
  final int initialTab;

  const BackupRestoreScreen({super.key, this.initialTab = 0});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Uint8List? _selectedRestoreBytes;
  String? _selectedRestoreFileName;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _selectRestoreFile(Uint8List bytes, String fileName) {
    setState(() {
      _selectedRestoreBytes = bytes;
      _selectedRestoreFileName = fileName;
    });
  }

  Future<void> _selectAutomaticBackup(AutomaticBackupFile item) async {
    if (await item.file.length() > BackupCrypto.maxBackupBytesLimit) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'O backup excede o limite de 200 MB.',
        );
      }
      return;
    }
    final bytes = await item.file.readAsBytes();
    if (!mounted) return;
    _selectRestoreFile(bytes, item.file.uri.pathSegments.last);
    _tabController.animateTo(2);
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      appBar: AppBar(
        title: const Text('Backups'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Manual'),
            Tab(text: 'Automático'),
            Tab(text: 'Restaurar'),
          ],
        ),
      ),
      body: ResponsiveCenter(
        child: TabBarView(
          controller: _tabController,
          children: [
            const ManualBackupTab(),
            AutomaticBackupTab(onSelectBackup: _selectAutomaticBackup),
            RestoreBackupTab(
              bytes: _selectedRestoreBytes,
              fileName: _selectedRestoreFileName,
              onFileSelected: _selectRestoreFile,
            ),
          ],
        ),
      ),
    );
  }
}
