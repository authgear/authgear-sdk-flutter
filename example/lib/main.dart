import 'package:http/http.dart' as http;
import 'dart:async' show StreamSubscription;
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart' hide ColorScheme;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart'
    show SharedPreferences;
import 'package:flutter_authgear/flutter_authgear.dart';

const redirectURI = "com.authgear.exampleapp.flutter://host/path";
var wechatRedirectURI = "";

const _nativeMethodChannel = MethodChannel("example");

ColorScheme colorSchemeFromContext(BuildContext context) {
  final brightness = MediaQuery.of(context).platformBrightness;
  switch (brightness) {
    case Brightness.light:
      return ColorScheme.light;
    case Brightness.dark:
      return ColorScheme.dark;
  }
}

class MyHTTPClient extends http.BaseClient {
  final http.Client _inner;

  MyHTTPClient(this._inner);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers["x-custom-header"] = "42";
    return _inner.send(request);
  }
}

void main() {
  if (Platform.isIOS) {
    wechatRedirectURI =
        "https://authgear-demo-flutter.oursky.codes/authgear/open_wechat_app";
  }
  if (Platform.isAndroid) {
    wechatRedirectURI =
        "com.authgear.exampleapp.flutter://host/open_wechat_app";
  }
  // debugPaintSizeEnabled = true;
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

final ios = BiometricOptionsIOS(
  localizedReason: "Use biometric to sign in",
  localizedCancelTitle: "Customized Cancel",
  constraint: BiometricAccessConstraintIOS.biometryCurrentSet,
  policy: BiometricLAPolicy.deviceOwnerAuthenticationWithBiometrics,
);

final android = BiometricOptionsAndroid(
  title: "Sign in with biometric",
  subtitle: "Sign in securely with biometric",
  description: "Use your enrolled biometric to sign in",
  negativeButtonText: "Customized Cancel",
  allowedAuthenticatorsOnEnable: [
    BiometricAuthenticatorAndroid.biometricStrong
  ],
  allowedAuthenticatorsOnAuthenticate: [
    BiometricAuthenticatorAndroid.biometricStrong,
    BiometricAuthenticatorAndroid.deviceCredential
  ],
  invalidatedByBiometricEnrollment: true,
);

String _showError(dynamic e) {
  if (e is BiometricPrivateKeyNotFoundException) {
    if (Platform.isIOS) {
      return "Your Touch ID or Face ID has changed. For security reason, you have to set up biometric authentication again.";
    }
    if (Platform.isAndroid) {
      return "Your biometric info has changed. For security reason, you have to set up biometric authentication again.";
    }
  }
  if (e is BiometricNoEnrollmentException) {
    if (Platform.isIOS) {
      return "You do not have Face ID or Touch ID set up yet. Please set it up first.";
    }
    if (Platform.isAndroid) {
      return "You have not set up biometric yet. Please set up your fingerprint or face.";
    }
  }
  if (e is BiometricNotSupportedOrPermissionDeniedException) {
    if (Platform.isIOS) {
      return "If the developer should performed checking, then it is likely that you have denied the permission of Face ID. Please enable it in Settings";
    }
    if (Platform.isAndroid) {
      return "Your device does not support biometric. The developer should have checked this and not letting you to see feature that requires biometric";
    }
  }
  if (e is BiometricNoPasscodeException) {
    if (Platform.isIOS) {
      return "You device does not have passcode set up. Please set up a passcode.";
    }
    if (Platform.isAndroid) {
      return "You device does not have credential set up. Please set up either a PIN, a pattern or a password.";
    }
  }
  if (e is BiometricLockoutException) {
    return "The biometric is locked out due to too many failed attempts. The developer should handle this error by using normal authentication as a fallback. So normally you should not see this error";
  }
  if (e is OAuthException) {
    return "OAuthException: ${e.error} ${e.errorDescription}";
  }
  if (e is ServerException) {
    return "ServerException: ${e.name} ${e.reason} ${e.message}";
  }
  if (e is AuthgearException) {
    return "AuthgearException: ${e.underlyingException}";
  }

  return "$e";
}

class TextFieldWithLabel extends StatelessWidget {
  final String label;
  final String hintText;
  final TextEditingController controller;

  const TextFieldWithLabel({
    Key? key,
    required this.label,
    required this.hintText,
    required this.controller,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(label),
        ),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hintText,
          ),
        ),
      ],
    );
  }
}

class SwitchWithLabel extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchWithLabel({
    Key? key,
    required this.label,
    required this.value,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class RadioOption<T> {
  final String label;
  final T? value;

  RadioOption({required this.label, required this.value});
}

class RadioGroup<T> extends StatelessWidget {
  final String title;
  final T? groupValue;
  final List<RadioOption<T>> options;
  final ValueChanged<T?> onChanged;

  const RadioGroup({
    Key? key,
    required this.title,
    required this.groupValue,
    required this.options,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            child: Text(title),
          ),
        ),
        for (var option in options)
          RadioListTile<T?>(
            value: option.value,
            groupValue: groupValue,
            onChanged: onChanged,
            title: Text(option.label),
          ),
      ],
    );
  }
}

class SessionStateButton extends StatelessWidget {
  final SessionState sessionState;
  final SessionState targetState;
  final void Function()? onPressed;
  final String label;

  const SessionStateButton({
    Key? key,
    required this.sessionState,
    required this.targetState,
    required this.onPressed,
    required this.label,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: sessionState == targetState ? onPressed : null,
      child: Text(label),
    );
  }
}

List<String>? _parseScopes(String scopes) {
  final list = scopes.split(RegExp(r"\s+")).where((s) => s.isNotEmpty).toList();
  return list.isEmpty ? null : list;
}

class _MyAppState extends State<MyApp> {
  Authgear _authgear = Authgear(endpoint: "", clientID: "");
  late SharedPreferences _sharedPreferences;
  final TextEditingController _endpointController = TextEditingController();
  final TextEditingController _clientIDController = TextEditingController();
  final TextEditingController _authenticationFlowGroupController =
      TextEditingController();
  final TextEditingController _resourceController = TextEditingController();
  final TextEditingController _scopesController = TextEditingController();
  final TextEditingController _preAuthenticatedURLClientIDController =
      TextEditingController();
  final TextEditingController _preAuthenticatedURLRedirectURIController =
      TextEditingController();
  StreamSubscription<SessionStateChangeEvent>? _sub;
  bool _loading = false;
  bool _useTransientTokenStorage = false;
  bool _isSsoEnabled = false;
  bool _isPreAuthenticatedURLEnabled = false;
  bool _useWebKitWebView = false;
  bool _isBiometricEnabled = false;
  bool get _unconfigured {
    return _authgear.endpoint != _endpointController.text ||
        _authgear.clientID != _clientIDController.text;
  }

  UserInfo? _userInfo;
  bool get _isAnonymous {
    final userInfo = _userInfo;
    if (userInfo == null) {
      return false;
    }
    return userInfo.isAnonymous;
  }

  AuthenticationPage? _page;
  ColorScheme? _colorScheme;

  ColorScheme? _getColorScheme(BuildContext context) {
    if (_colorScheme != null) {
      return _colorScheme;
    }
    return colorSchemeFromContext(context);
  }

  @override
  void initState() {
    super.initState();
    _endpointController.addListener(() {
      setState(() {});
    });
    _clientIDController.addListener(() {
      setState(() {});
    });

    void init() async {
      _sharedPreferences = await SharedPreferences.getInstance();
      final endpoint = _sharedPreferences.getString("authgear.endpoint");
      final clientID = _sharedPreferences.getString("authgear.clientID");
      if (endpoint != null && clientID != null) {
        _endpointController.text = endpoint;
        _clientIDController.text = clientID;
      }
    }

    init();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _endpointController.dispose();
    _clientIDController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Builder(
        builder: (BuildContext context) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Plugin example app'),
            ),
            body: ListView(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Client ID",
                    hintText: "Enter client ID",
                    controller: _clientIDController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Endpoint",
                    hintText: "Enter Authgear endpoint",
                    controller: _endpointController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Authentication Flow Group",
                    hintText: "Enter flow group",
                    controller: _authenticationFlowGroupController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Resource",
                    hintText: "Enter resource URI",
                    controller: _resourceController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Scopes",
                    hintText: "Enter resource scopes separated by space",
                    controller: _scopesController,
                  ),
                ),
                RadioGroup<AuthenticationPage>(
                  title: "Intial Page",
                  groupValue: _page,
                  options: [
                    RadioOption(
                      label: "Unset",
                      value: null,
                    ),
                    RadioOption(
                      label: "login",
                      value: AuthenticationPage.login,
                    ),
                    RadioOption(
                      label: "signup",
                      value: AuthenticationPage.signup,
                    ),
                  ],
                  onChanged: (newPage) {
                    setState(() {
                      _page = newPage;
                    });
                  },
                ),
                RadioGroup<ColorScheme>(
                  title: "Color Scheme",
                  groupValue: _colorScheme,
                  options: [
                    RadioOption(
                      label: "Use System",
                      value: null,
                    ),
                    RadioOption(
                      label: ColorScheme.light.name,
                      value: ColorScheme.light,
                    ),
                    RadioOption(
                      label: ColorScheme.dark.name,
                      value: ColorScheme.dark,
                    ),
                  ],
                  onChanged: (newColorScheme) {
                    setState(() {
                      _colorScheme = newColorScheme;
                    });
                  },
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  child: SwitchWithLabel(
                    label: "Use TransientTokenStorage",
                    value: _useTransientTokenStorage,
                    onChanged: (newValue) {
                      setState(() {
                        _useTransientTokenStorage = newValue;
                      });
                    },
                  ),
                ),
                Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: SwitchWithLabel(
                      label: "Is SSO Enabled",
                      value: _isSsoEnabled,
                      onChanged: (newValue) {
                        setState(() {
                          _isSsoEnabled = newValue;
                        });
                      },
                    )),
                Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: SwitchWithLabel(
                      label: "Use WebKit WebView",
                      value: _useWebKitWebView,
                      onChanged: (newValue) {
                        setState(() {
                          _useWebKitWebView = newValue;
                        });
                      },
                    )),
                Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: SwitchWithLabel(
                      label: "Pre-Authenticated URL",
                      value: _isPreAuthenticatedURLEnabled,
                      onChanged: (newValue) {
                        setState(() {
                          _isPreAuthenticatedURLEnabled = newValue;
                        });
                      },
                    )),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Pre-Authenticated URL Client ID",
                    hintText: "Enter Client ID",
                    controller: _preAuthenticatedURLClientIDController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: TextFieldWithLabel(
                    label: "Pre-Authenticated URL Redirect URI",
                    hintText: "Enter Redirect URI",
                    controller: _preAuthenticatedURLRedirectURIController,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: Text(
                      "SessionState: ${_authgear.sessionState.toString()}"),
                ),
                TextButton(
                  onPressed: () {
                    _onPressConfigure(context);
                  },
                  child: const Text("Configure"),
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.noSession,
                  label: "Authenticate",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressAuthenticate(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.noSession,
                  label: "Authenticate Anonymously",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressAuthenticateAnonymously(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Promote Anonymous User",
                  onPressed: _unconfigured || _loading || !_isAnonymous
                      ? null
                      : () {
                          _onPressPromoteAnonymousUser(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.noSession,
                  label: "Authenticate Biometric",
                  onPressed: _unconfigured || _loading || !_isBiometricEnabled
                      ? null
                      : () {
                          _onPressAuthenticateBiometric(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Reauthenticate (web-only)",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressReauthenticateWeb(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Reauthenticate (biometric or web)",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressReauthenticate(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Enable Biometric",
                  onPressed: _unconfigured ||
                          _loading ||
                          _isBiometricEnabled ||
                          _isAnonymous
                      ? null
                      : () {
                          _onPressEnableBiometric(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Disable Biometric",
                  onPressed: _unconfigured || _loading || !_isBiometricEnabled
                      ? null
                      : () {
                          _onPressDisableBiometric(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Pre-Authenticated URL",
                  onPressed: _unconfigured ||
                          _loading ||
                          !_isPreAuthenticatedURLEnabled
                      ? null
                      : () {
                          _onPressPreAuthenticatedURL(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Get UserInfo",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressGetUserInfo(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Refresh Access Token",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressRefreshAccessToken(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Open Settings",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressOpenSettings(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Manage Passkeys",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressOpenPasskeySettings(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Change Password",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressChangePassword(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Add Email",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressAddEmail(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Add Phone",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressAddPhone(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Add Username",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressAddUsername(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Change Email",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressChangeEmail(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Change Phone",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressChangePhoneNumber(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Change Username",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressChangeUsername(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Delete Account",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressDeleteAccount(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Show auth_time",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressShowAuthTime(context);
                        },
                ),
                SessionStateButton(
                  sessionState: _authgear.sessionState,
                  targetState: SessionState.authenticated,
                  label: "Logout",
                  onPressed: _unconfigured || _loading
                      ? null
                      : () {
                          _onPressLogout(context);
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _syncAuthgearState() async {
    final isBiometricEnabled = await _authgear.isBiometricEnabled();
    setState(() {
      _isBiometricEnabled = isBiometricEnabled;
    });
  }

  Future<void> _onPressAuthenticate(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final userInfo = await _authgear.authenticate(
        redirectURI: redirectURI,
        page: _page,
        colorScheme: _getColorScheme(context),
        wechatRedirectURI: wechatRedirectURI,
        authenticationFlowGroup: _authenticationFlowGroupController.text,
      );
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressAuthenticateAnonymously(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final userInfo = await _authgear.authenticateAnonymously();
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressPromoteAnonymousUser(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final userInfo = await _authgear.promoteAnonymousUser(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
        wechatRedirectURI: wechatRedirectURI,
      );
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressAuthenticateBiometric(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final userInfo = await _authgear.authenticateBiometric(
        ios: ios,
        android: android,
      );
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressReauthenticateWeb(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.refreshIDToken();
      if (!_authgear.canReauthenticate) {
        throw Exception("canReauthenticate returns false for the current user");
      }
      final userInfo = await _authgear.reauthenticate(
        redirectURI: redirectURI,
        wechatRedirectURI: wechatRedirectURI,
        authenticationFlowGroup: _authenticationFlowGroupController.text,
      );
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressReauthenticate(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.refreshIDToken();
      if (!_authgear.canReauthenticate) {
        throw Exception("canReauthenticate returns false for the current user");
      }
      final userInfo = await _authgear.reauthenticate(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
        wechatRedirectURI: wechatRedirectURI,
        biometricIOS: ios,
        biometricAndroid: android,
      );
      setState(() {
        _userInfo = userInfo;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressGetUserInfo(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final userInfo = await _authgear.getUserInfo();
      setState(() {
        _userInfo = userInfo;
      });
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text("User Info"),
            content: SingleChildScrollView(
              child: Text(
                  const JsonEncoder.withIndent("  ").convert(userInfo.raw)),
            ),
            actions: [
              TextButton(
                child: const Text("OK"),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  // Unlike _onPressGetUserInfo(), this does NOT chain any follow-up request
  // after refresh, so the refresh result (e.g. invalid_grant vs
  // invalid_dpop_proof) is not masked by a subsequent request made with a
  // stale/missing access token.
  Future<void> _onPressRefreshAccessToken(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.refreshAccessToken();
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text("Refresh Access Token"),
            content: Text(
                "Refreshed access token successfully.\nsessionState: ${_authgear.sessionState}"),
            actions: [
              TextButton(
                child: const Text("OK"),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressLogout(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.logout();
      setState(() {
        _userInfo = null;
      });
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressConfigure(BuildContext context) async {
    final endpoint = _endpointController.text;
    final clientID = _clientIDController.text;

    final authgear = Authgear(
      endpoint: endpoint,
      clientID: clientID,
      isSsoEnabled: _isSsoEnabled,
      preAuthenticatedURLEnabled: _isPreAuthenticatedURLEnabled,
      tokenStorage: _useTransientTokenStorage ? TransientTokenStorage() : null,
      uiImplementation: _useWebKitWebView
          ? WebKitWebViewUIImplementation(
              options: WebKitWebViewUIImplementationOptions(
                ios: WebKitWebViewUIImplementationOptionsIOS(
                  modalPresentationStyle: ModalPresentationStyle.fullScreen,
                  isInspectable: true,
                  wechatRedirectURI: wechatRedirectURI,
                ),
                android: WebKitWebViewUIImplementationOptionsAndroid(
                  wechatRedirectURI: wechatRedirectURI,
                  actionBarBackgroundColor: 0x00ffffff,
                  actionBarButtonTintColor: 0xff000000,
                ),
                sendWechatAuthRequest: _sendWechatAuthRequest,
                // The Custom UI of the demo project, so that it can use the passkey on page load.
                bridgeAllowedOrigins: [
                  "https://ui.demo-app2app.qa.authgear-staging.com",
                ],
              ),
            )
          : null,
      httpClient: MyHTTPClient(http.Client()),
    );
    _sub?.cancel();
    setState(() {
      _authgear = authgear;
      // Attach the listener before configure()/getUserInfo() below run, so
      // their session-state-change events (e.g. the initial foundToken, or
      // an invalid_grant/invalid_dpop_proof-driven clear) are not silently
      // dropped: onSessionStateChange is a broadcast stream and does not
      // buffer events for listeners that subscribe late.
      _sub = authgear.onSessionStateChange.listen((e) {
        print(
          "onSessionStateChange: sessionState=${e.instance.sessionState} reason=${e.reason} error=${e.error}",
        );
        final error = e.error;
        if (error is OAuthException) {
          if (error.error == "invalid_grant") {
            print("onSessionStateChange: error is invalid_grant");
          } else if (error.error == "invalid_dpop_proof") {
            print("onSessionStateChange: error is invalid_dpop_proof");
          }
        }
        _syncAuthgearState();
      });
    });
    // Configure passes them as the defaults of the methods that take them.
    await authgear.configure(
      resource:
          _resourceController.text.isEmpty ? null : _resourceController.text,
      scopes: _parseScopes(_scopesController.text),
    );
    await _sharedPreferences.setString(
      "authgear.endpoint",
      endpoint,
    );
    await _sharedPreferences.setString(
      "authgear.clientID",
      clientID,
    );

    UserInfo? userInfo;
    if (authgear.sessionState == SessionState.authenticated) {
      // The session might already be unusable (e.g. invalid_grant or
      // invalid_dpop_proof) even though sessionState optimistically says
      // authenticated. Fall back to "not logged in" instead of crashing.
      try {
        userInfo = await authgear.getUserInfo();
      } catch (e) {
        onError(context, e);
      }
    }

    setState(() {
      _userInfo = userInfo;
    });
    await _syncAuthgearState();
  }

  Future<void> _onPressOpenSettings(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.open(
        page: SettingsPage.settings,
        colorScheme: _getColorScheme(context),
        wechatRedirectURI: wechatRedirectURI,
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressOpenPasskeySettings(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.open(
        page: SettingsPage.passkey,
        colorScheme: _getColorScheme(context),
        wechatRedirectURI: wechatRedirectURI,
      );
    } catch (e) {
      if (context.mounted) {
        onError(context, e);
      }
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressChangePassword(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.changePassword(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressDeleteAccount(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.deleteAccount(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressAddEmail(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.addEmail(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressAddPhone(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.addPhone(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressAddUsername(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.addUsername(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressChangeEmail(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final info = await _authgear.getUserInfo();
      final email = info.email;
      if (email == null) {
        throw Exception("User have no email");
      }
      await _authgear.changeEmail(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
        originalEmail: email,
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressChangePhoneNumber(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final info = await _authgear.getUserInfo();
      final phoneNumber = info.phoneNumber;
      if (phoneNumber == null) {
        throw Exception("User have no phone");
      }
      await _authgear.changePhoneNumber(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
        originalPhoneNumber: phoneNumber,
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressChangeUsername(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      final info = await _authgear.getUserInfo();
      final username = info.preferredUsername;
      if (username == null) {
        throw Exception("User have no username");
      }
      await _authgear.changeUsername(
        redirectURI: redirectURI,
        colorScheme: _getColorScheme(context),
        originalUsername: username,
      );
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressShowAuthTime(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("auth_time"),
          content: Text("${_authgear.authTime}"),
          actions: [
            TextButton(
              child: const Text("OK"),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _onPressEnableBiometric(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.checkBiometricSupported(
        ios: ios,
        android: android,
      );
      await _authgear.enableBiometric(
        ios: ios,
        android: android,
      );
      await _syncAuthgearState();
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressDisableBiometric(BuildContext context) async {
    try {
      setState(() {
        _loading = true;
      });
      await _authgear.disableBiometric();
      await _syncAuthgearState();
    } catch (e) {
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _onPressPreAuthenticatedURL(BuildContext context) async {
    final clientID = _clientIDController.text;
    final endpoint = _endpointController.text;
    final preAuthenticatedURLRedirectURI =
        _preAuthenticatedURLRedirectURIController.text;
    final preAuthenticatedURLClientID =
        _preAuthenticatedURLClientIDController.text;
    final shouldUseAnotherBrowser = preAuthenticatedURLRedirectURI.isNotEmpty;
    String targetRedirectURI = redirectURI;
    String targetClientID = clientID;
    if (preAuthenticatedURLRedirectURI.isNotEmpty) {
      targetRedirectURI = preAuthenticatedURLRedirectURI;
    }
    if (preAuthenticatedURLClientID.isNotEmpty) {
      targetClientID = preAuthenticatedURLClientID;
    }
    try {
      setState(() {
        _loading = true;
      });
      final url = await _authgear.makePreAuthenticatedURL(
        webApplicationClientID: targetClientID,
        webApplicationURI: targetRedirectURI,
      );
      final uiImpl = WebKitWebViewUIImplementation();
      if (!shouldUseAnotherBrowser) {
        // Use webkit webview to open the url and set the cookie
        await uiImpl.openAuthorizationURL(
          url: url.toString(),
          redirectURI: redirectURI,
          shareCookiesWithDeviceBrowser: true,
        );
        // Then start a auth to prove it is working
        final newContainer = Authgear(
          name: "preAuthenticatedURL",
          endpoint: endpoint,
          clientID: targetClientID,
          tokenStorage: TransientTokenStorage(),
          isSsoEnabled: true,
          uiImplementation: uiImpl,
        );
        await newContainer.authenticate(
          redirectURI: redirectURI,
        );
        final _ = await newContainer.getUserInfo();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text("Success"),
              content: const Text("Logged in successfully"),
              actions: [
                TextButton(
                  child: const Text("OK"),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      } else {
        // This will be redirected to preAuthenticatedURLRedirectURI and never close,
        // so we do not await
        uiImpl.openAuthorizationURL(
          url: url.toString(),
          redirectURI: redirectURI,
          shareCookiesWithDeviceBrowser: true,
        );
      }
    } catch (e) {
      if (e is PreAuthenticatedURLNotAllowedError) {
        // The current session is not allowed to make pre-authenticated url
      }
      onError(context, e);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _sendWechatAuthRequest(String state) async {
    try {
      final code =
          await _nativeMethodChannel.invokeMethod("sendWechatAuthRequest", {
        "state": state,
      });
      await _authgear.wechatAuthCallback(state: state, code: code);
    } on PlatformException catch (e) {
      print("exception: $e");
    }
  }

  void onError(BuildContext context, dynamic e) {
    if (e is CancelException) {
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Error"),
          content: Text(_showError(e)),
          actions: [
            TextButton(
              child: const Text("OK"),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }
}
