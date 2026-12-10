import 'authflow_data.dart';
import 'authflow_enums.dart';

/// The current step of a flow.
class AuthflowAction {
  final AuthflowActionType type;
  final AuthflowIdentification? identification;
  final AuthflowAuthentication? authentication;
  final AuthflowData data;

  /// `type` as the server sent it, so an app can read a value this SDK does not know. It is `""` when the server sent none.
  final String rawType;
  final String? rawIdentification;
  final String? rawAuthentication;

  /// `action.data` as the server sent it, with every field. It cannot be modified.
  final Map<String, dynamic> rawData;

  AuthflowAction({
    required this.type,
    required this.identification,
    required this.authentication,
    required this.data,
    required this.rawType,
    required this.rawIdentification,
    required this.rawAuthentication,
    required this.rawData,
  });
}
