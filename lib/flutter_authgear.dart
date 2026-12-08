/// Authgear Flutter SDK.
///
/// To get started, create an instance of [Authgear].
/// You should use a single instance throughout the app.
///
/// The session state could change at any given time,
/// subscribe to [Authgear.onSessionStateChange] to listen for any state change event.
///
/// Use [Authgear.authenticate] to authenticate the end user.
///
/// Use [Authgear.open] to open the settings page to let the end-user to manage their account settings.
///
/// Use [Authgear.authflow] to authenticate the end user with your own UI instead of AuthUI.
///
/// Use [Authgear.wrapHttpClient] to make a [Client] capable of injecting access token into Authorization header.
library authgear;

import 'package:http/http.dart' show Client;

export 'src/type.dart'
    show
        SessionState,
        SessionStateChangeReason,
        PromptOption,
        ColorScheme,
        AuthenticationPage,
        SettingsPage,
        UserInfo,
        BiometricAuthenticatorAndroid,
        BiometricAccessConstraintIOS,
        BiometricOptionsAndroid,
        BiometricOptionsIOS,
        BiometricLAPolicy;
export 'src/storage.dart'
    show TokenStorage, TransientTokenStorage, PersistentTokenStorage;
export 'src/container.dart' show SessionStateChangeEvent, Authgear;
export 'src/experimental.dart' show AuthgearExperimental, AuthenticateRequest;
export 'src/authflow.dart' show Authflow;
export 'src/authflow_state.dart'
    show AuthflowState, AuthflowLoginLinkState, AuthflowFinishedState;
export 'src/authflow_action.dart' show AuthflowAction;
export 'src/authflow_login_link.dart' show AuthflowLoginLinkWait;
export 'src/authflow_input.dart' show AuthflowInput;
export 'src/authflow_exceptions.dart'
    show AuthflowInvalidLinkException, AuthflowInvalidSerializedStateException;
export 'src/authflow_enums.dart'
    show
        AuthflowType,
        AuthflowActionType,
        AuthflowIdentification,
        AuthflowAuthentication,
        AuthflowOtpForm,
        AuthflowOobChannel,
        AuthflowDeliveryStatus,
        AuthflowOAuthProviderStatus,
        AuthflowBotProtectionProviderType,
        AuthflowAccountLinkingAction,
        AuthflowForceChangePasswordReason,
        AuthflowFormFieldType;
export 'src/authflow_data.dart'
    show
        AuthflowData,
        AuthflowEmptyData,
        AuthflowUnknownData,
        AuthflowIdentificationData,
        AuthflowAuthenticationData,
        AuthflowOAuthData,
        AuthflowAccountLinkingIdentificationData,
        AuthflowCreateAuthenticatorData,
        AuthflowViewRecoveryCodeData,
        AuthflowFillFormData,
        AuthflowSelectOobOtpChannelsData,
        AuthflowVerifyOobOtpData,
        AuthflowCreatePasskeyData,
        AuthflowCreateTotpData,
        AuthflowNewPasswordData,
        AuthflowAccountRecoveryIdentificationData,
        AuthflowAccountRecoverySelectDestinationData,
        AuthflowAccountRecoveryVerifyCodeData,
        AuthflowFinishedData;
export 'src/authflow_options.dart'
    show
        AuthflowBotProtection,
        AuthflowPasswordHistory,
        AuthflowPasswordPolicy,
        AuthflowFormFieldConstraints,
        AuthflowFormField,
        AuthflowForm,
        AuthflowIdentificationOption,
        AuthflowAuthenticationOption,
        AuthflowCreateAuthenticatorTarget,
        AuthflowCreateAuthenticatorOption,
        AuthflowAccountLinkingOption,
        AuthflowAccountRecoveryIdentificationOption,
        AuthflowAccountRecoveryDestinationOption;
export 'src/exception.dart'
    show
        AuthgearException,
        CancelException,
        OAuthException,
        ServerException,
        AuthgearRuntimeException,
        BiometricPrivateKeyNotFoundException,
        BiometricNotSupportedOrPermissionDeniedException,
        BiometricNoPasscodeException,
        BiometricNoEnrollmentException,
        BiometricLockoutException,
        PreAuthenticatedURLNotAllowedError,
        PreAuthenticatedURLDeviceSecretNotFoundError,
        PreAuthenticatedURLIDTokenNotFoundError,
        PreAuthenticatedURLInsufficientScopeError;
export 'src/ui_implementation.dart'
    show
        UIImplementation,
        DeviceBrowserUIImplementation,
        ModalPresentationStyle,
        WebKitWebViewUIImplementation,
        WebKitWebViewUIImplementationOptions,
        WebKitWebViewUIImplementationOptionsIOS,
        WebKitWebViewUIImplementationOptionsAndroid;
