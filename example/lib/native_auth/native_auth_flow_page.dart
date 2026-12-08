import 'dart:async';

import 'package:flutter/material.dart' hide ColorScheme;
import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

String describeNativeAuthError(Object e) {
  if (e is AuthgearRuntimeException) {
    return e.message;
  }
  if (e is AuthflowInvalidLinkException) {
    return "The link cannot be used: it has no code.";
  }
  if (e is OAuthException) {
    return "OAuthException: ${e.error} ${e.errorDescription ?? ""}";
  }
  if (e is ServerException) {
    return "${e.reason}: ${e.message}";
  }
  if (e is AuthgearException) {
    return "AuthgearException: ${e.underlyingException}";
  }
  if (e is NativeAuthUnexpectedStepException) {
    return e.message;
  }
  return "$e";
}

class _Form {
  final String message;
  final List<NativeAuthField> fields;
  final List<TextEditingController> controllers;
  final String buttonTitle;
  final List<String> extraButtons;
  final Completer<NativeAuthSubmission> completer;

  _Form(this.message, this.fields, this.controllers, this.buttonTitle,
      this.extraButtons, this.completer);
}

/// Shows the steps of one flow, one form at a time.
class NativeAuthFlowPage extends StatefulWidget {
  final String title;
  final Authgear authgear;
  final NativeAuthFlow flow;

  const NativeAuthFlowPage({
    super.key,
    required this.title,
    required this.authgear,
    required this.flow,
  });

  @override
  State<NativeAuthFlowPage> createState() => _NativeAuthFlowPageState();
}

class _NativeAuthFlowPageState extends State<NativeAuthFlowPage>
    implements NativeAuthScreen {
  _Form? _form;
  bool _busy = false;
  bool _closed = false;

  @override
  Authgear get authgear => widget.authgear;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final userInfo = await widget.flow.run(this);
      if (!_closed && mounted) {
        Navigator.of(context).pop(userInfo);
      }
    } on NativeAuthClosedException {
      // The user left the page.
    } catch (e) {
      if (!_closed && mounted) {
        await showMessage(describeNativeAuthError(e));
        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  @override
  void dispose() {
    _closed = true;
    final form = _form;
    if (form != null && !form.completer.isCompleted) {
      form.completer.completeError(const NativeAuthClosedException());
    }
    super.dispose();
  }

  @override
  Future<NativeAuthSubmission> showForm({
    required String message,
    required List<NativeAuthField> fields,
    required String buttonTitle,
    List<String> extraButtons = const [],
  }) {
    if (_closed) {
      throw const NativeAuthClosedException();
    }
    final completer = Completer<NativeAuthSubmission>();
    setState(() {
      _form = _Form(
        message,
        fields,
        [for (final _ in fields) TextEditingController()],
        buttonTitle,
        extraButtons,
        completer,
      );
    });
    return completer.future;
  }

  @override
  Future<NativeAuthSubmission?> showFormUntil({
    required Future<void> until,
    required String message,
    required List<NativeAuthField> fields,
    required String buttonTitle,
    List<String> extraButtons = const [],
  }) {
    final submission = showForm(
      message: message,
      fields: fields,
      buttonTitle: buttonTitle,
      extraButtons: extraButtons,
    );
    final form = _form;
    final ended = until.then<NativeAuthSubmission?>(
      (_) => null,
      onError: (_) => null,
    );
    return Future.any<NativeAuthSubmission?>([submission, ended]).then((r) {
      if (r == null && !_closed && mounted && identical(_form, form)) {
        setState(() {
          _form = null;
        });
      }
      return r;
    });
  }

  @override
  Future<T?> run<T>(Future<T> Function() task) async {
    if (_closed) {
      throw const NativeAuthClosedException();
    }
    setState(() {
      _busy = true;
    });
    try {
      return await task();
    } catch (e) {
      if (!_closed && mounted) {
        await showMessage(describeNativeAuthError(e));
      }
      return null;
    } finally {
      if (!_closed && mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Future<void> showMessage(String message) {
    if (_closed || !mounted) {
      return Future.value();
    }
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  void _submit(_Form form, String? extraButton) {
    final values = <String, String>{
      for (var i = 0; i < form.fields.length; i++)
        form.fields[i].key: form.controllers[i].text.trim(),
    };
    setState(() {
      _form = null;
    });
    form.completer.complete(NativeAuthSubmission(values, extraButton));
  }

  @override
  Widget build(BuildContext context) {
    final form = _form;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (form != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(form.message),
              ),
              for (var i = 0; i < form.fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: form.controllers[i],
                    obscureText: form.fields[i].obscure,
                    keyboardType: form.fields[i].keyboardType,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: form.fields[i].label,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _submit(form, null),
                child: Text(form.buttonTitle),
              ),
              for (final extra in form.extraButtons)
                TextButton(
                  onPressed: _busy ? null : () => _submit(form, extra),
                  child: Text(extra),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
