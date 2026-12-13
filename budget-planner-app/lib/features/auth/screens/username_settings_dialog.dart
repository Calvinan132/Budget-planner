import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/auth_controller.dart';
import 'auth_form_support.dart';

class UsernameSettingsDialog extends ConsumerStatefulWidget {
  const UsernameSettingsDialog({super.key});

  @override
  ConsumerState<UsernameSettingsDialog> createState() =>
      _UsernameSettingsDialogState();
}

class _UsernameSettingsDialogState
    extends ConsumerState<UsernameSettingsDialog> {
  final _input = TextEditingController();
  late Future<String?> _username;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _username = ref.read(authServiceProvider).getUsername();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final username = _input.text.trim().toLowerCase();
    final error = validateAuthUsername(username);
    setState(() => _error = error);
    if (error != null) return;
    setState(() => _saving = true);
    try {
      await ref.read(authServiceProvider).setUsername(username);
      if (mounted) setState(() => _username = Future.value(username));
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _username,
      builder: (context, snapshot) {
        final loaded = snapshot.connectionState == ConnectionState.done;
        final canSet = loaded && !snapshot.hasError && snapshot.data == null;
        return AlertDialog(
          scrollable: true,
          title: const Text('Tên đăng nhập'),
          content: switch ((loaded, snapshot.hasError, snapshot.data)) {
            (false, _, _) => const LinearProgressIndicator(),
            (true, true, _) =>
              const Text('Chưa thể tải tên đăng nhập. Vui lòng thử lại.'),
            (true, false, final String username) => SelectableText(username),
            _ => TextField(
                controller: _input,
                enabled: !_saving,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Chọn tên đăng nhập',
                  helperText: 'Tên đăng nhập chỉ thiết lập một lần',
                  errorMaxLines: 3,
                  errorText: _error,
                ),
              ),
          },
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
            if (canSet)
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Đang lưu…' : 'Lưu tên đăng nhập'),
              ),
            if (snapshot.hasError)
              TextButton(
                onPressed: () => setState(() =>
                    _username = ref.read(authServiceProvider).getUsername()),
                child: const Text('Thử lại'),
              ),
          ],
        );
      },
    );
  }
}
