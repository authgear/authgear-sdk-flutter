import 'package:flutter/material.dart' hide ColorScheme;
import 'package:flutter_authgear/flutter_authgear.dart';

/// A field of a form.
class NativeAuthField {
  final String key;
  final String label;
  final bool obscure;
  final TextInputType keyboardType;

  const NativeAuthField(
    this.key,
    this.label, {
    this.obscure = false,
    this.keyboardType = TextInputType.text,
  });

  static const email = NativeAuthField("value", "Email",
      keyboardType: TextInputType.emailAddress);
  static const phone = NativeAuthField(
      "value", "Phone number, such as +85212345678",
      keyboardType: TextInputType.phone);
  static const code =
      NativeAuthField("value", "Code", keyboardType: TextInputType.number);
  static const password = NativeAuthField("value", "Password", obscure: true);
  static const newPassword =
      NativeAuthField("value", "New password", obscure: true);
  static const link =
      NativeAuthField("value", "Link", keyboardType: TextInputType.url);
}

/// What the user did on a form.
class NativeAuthSubmission {
  final Map<String, String> values;

  /// The label of the extra button the user tapped, or null for the main button.
  final String? extraButton;

  /// The text of the first field.
  String get value => values.values.first;

  NativeAuthSubmission(this.values, this.extraButton);
}

/// The page was closed while a flow was waiting for the user.
class NativeAuthClosedException implements Exception {
  const NativeAuthClosedException();
}

/// What a flow uses of the page that shows it.
abstract class NativeAuthScreen {
  Authgear get authgear;

  /// Shows a form and completes when the user taps a button. Throws [NativeAuthClosedException] when the page is gone.
  Future<NativeAuthSubmission> showForm({
    required String message,
    required List<NativeAuthField> fields,
    required String buttonTitle,
    List<String> extraButtons = const [],
  });

  /// Like [showForm], and returns null when [until] completes first (with a value or an error), which also removes the form.
  Future<NativeAuthSubmission?> showFormUntil({
    required Future<void> until,
    required String message,
    required List<NativeAuthField> fields,
    required String buttonTitle,
    List<String> extraButtons = const [],
  });

  /// Shows progress while [task] runs. An exception is shown in an alert and the result is null, so the flow can show
  /// the same step again.
  Future<T?> run<T>(Future<T> Function() task);

  Future<void> showMessage(String message);
}

/// A flow in the list. It returns the user when it signed one in.
abstract class NativeAuthFlow {
  Future<UserInfo?> run(NativeAuthScreen screen);
}
