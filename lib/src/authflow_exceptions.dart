import 'exception.dart';

/// The link cannot be used, because it has no `code`. Tell the user the link is invalid.
class AuthflowInvalidLinkException extends AuthgearException {
  const AuthflowInvalidLinkException() : super(null);
}

/// `restore` cannot read the string, for example one saved by an older SDK. Start a new flow.
class AuthflowInvalidSerializedStateException extends AuthgearException {
  const AuthflowInvalidSerializedStateException() : super(null);
}
