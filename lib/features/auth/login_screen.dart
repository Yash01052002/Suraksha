import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';

/// Suraksha login screen.
///
/// Full version:
/// - Firebase Phone Authentication
///
/// Demo version:
/// - Firebase Anonymous Authentication
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.auth,
  });

  final AuthService auth;

  @override
  State<LoginScreen> createState() =>
      _LoginScreenState();
}

class _LoginScreenState
    extends State<LoginScreen> {
  final TextEditingController
      _phoneCtrl =
      TextEditingController();

  final TextEditingController
      _codeCtrl =
      TextEditingController();

  final TextEditingController
      _nameCtrl =
      TextEditingController();

  String? _verificationId;

  bool _busy = false;
  bool _demoBusy = false;

  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();

    super.dispose();
  }

  // ============================================================
  // FULL VERSION — SEND OTP
  // ============================================================

  Future<void> _sendCode() async {
    final phone =
        _phoneCtrl.text.trim();

    if (phone.isEmpty) {
      setState(() {
        _error =
            'Enter your phone number with country code.';
      });

      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.auth.startPhoneAuth(
        phoneNumber: phone,

        onCodeSent: (
          verificationId,
        ) {
          if (!mounted) {
            return;
          }

          setState(() {
            _verificationId =
                verificationId;

            _busy = false;
          });
        },

        onVerified: (
          credential,
        ) async {
          await _finish();
        },

        onError: (
          FirebaseAuthException error,
        ) {
          if (!mounted) {
            return;
          }

          setState(() {
            _error =
                _friendlyAuthError(
              error,
            );

            _busy = false;
          });
        },
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error =
            _friendlyAuthError(e);

        _busy = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error =
            'Could not start phone verification: $e';

        _busy = false;
      });
    }
  }

  // ============================================================
  // FULL VERSION — CONFIRM OTP
  // ============================================================

  Future<void> _confirm() async {
    final verificationId =
        _verificationId;

    if (verificationId == null) {
      return;
    }

    final code =
        _codeCtrl.text.trim();

    if (code.length != 6) {
      setState(() {
        _error =
            'Enter the 6-digit verification code.';
      });

      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.auth.confirmCode(
        verificationId:
            verificationId,
        smsCode: code,
      );

      await _finish();
    } on FirebaseAuthException catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error =
            _friendlyAuthError(e);

        _busy = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error =
            'Verification failed: $e';

        _busy = false;
      });
    }
  }

  // ============================================================
  // FINISH LOGIN
  // ============================================================

  Future<void> _finish() async {
    try {
      final name =
          _nameCtrl.text.trim();

      await widget.auth.ensureProfile(
        name:
            name.isEmpty
                ? 'Friend'
                : name,
      );

      // The auth-state listener handles navigation.
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _busy = false;
        _demoBusy = false;

        _error =
            'Signed in, but profile setup failed: $e';
      });
    }
  }

  // ============================================================
  // DEMO MODE
  // ============================================================

  Future<void> _continueDemo() async {
    final name =
        _nameCtrl.text.trim();

    if (name.isEmpty) {
      setState(() {
        _error =
            'Enter your name before continuing in Demo Mode.';
      });

      return;
    }

    setState(() {
      _demoBusy = true;
      _error = null;
    });

    try {
      await widget.auth.signInDemo();

      await widget.auth.ensureProfile(
        name: name,
      );

      // Firebase auth-state listener handles navigation.
    } on FirebaseAuthException catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _demoBusy = false;

        _error =
            _friendlyAuthError(e);
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _demoBusy = false;

        _error =
            'Could not start Demo Mode: $e';
      });
    }
  }

  // ============================================================
  // FRIENDLY ERRORS
  // ============================================================

  String _friendlyAuthError(
    FirebaseAuthException error,
  ) {
    final code =
        error.code.toLowerCase();

    final message =
        error.message ?? '';

    if (code.contains(
          'billing',
        ) ||
        message.contains(
          'BILLING_NOT_ENABLED',
        )) {
      return 'Phone OTP is unavailable on the current Firebase '
          'plan. Use Demo Mode below.';
    }

    if (code ==
        'invalid-phone-number') {
      return 'The phone number is invalid. Include the country '
          'code, for example +91.';
    }

    if (code ==
        'invalid-verification-code') {
      return 'The verification code is incorrect.';
    }

    if (code ==
        'too-many-requests') {
      return 'Too many attempts. Please wait before trying again.';
    }

    if (code ==
        'network-request-failed') {
      return 'Network error. Check your internet connection.';
    }

    return message.isNotEmpty
        ? message
        : 'Authentication failed. Please try again.';
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final codeStage =
        _verificationId != null;

    final anyBusy =
        _busy || _demoBusy;

    return Scaffold(
      body: SafeArea(
        child:
            SingleChildScrollView(
          padding:
              const EdgeInsets.all(
            24,
          ),
          child: ConstrainedBox(
            constraints:
                BoxConstraints(
              minHeight:
                  MediaQuery.of(context)
                          .size
                          .height -
                      MediaQuery.of(context)
                          .padding
                          .vertical -
                      48,
            ),
            child: Column(
              mainAxisAlignment:
                  MainAxisAlignment
                      .center,
              crossAxisAlignment:
                  CrossAxisAlignment
                      .stretch,
              children: [
                const Icon(
                  Icons.shield_moon,
                  size: 72,
                  color:
                      Color(0xFFE53935),
                ),

                const SizedBox(
                  height: 12,
                ),

                Text(
                  'Welcome to Suraksha',
                  textAlign:
                      TextAlign.center,
                  style:
                      Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            fontWeight:
                                FontWeight
                                    .w800,
                          ),
                ),

                const SizedBox(
                  height: 8,
                ),

                const Text(
                  'Your personal safety companion',
                  textAlign:
                      TextAlign.center,
                  style: TextStyle(
                    color:
                        Colors.grey,
                  ),
                ),

                const SizedBox(
                  height: 32,
                ),

                if (!codeStage) ...[
                  TextField(
                    controller:
                        _nameCtrl,
                    enabled:
                        !anyBusy,
                    textInputAction:
                        TextInputAction
                            .next,
                    decoration:
                        const InputDecoration(
                      labelText:
                          'Your name',
                      prefixIcon:
                          Icon(
                        Icons
                            .person_outline,
                      ),
                      border:
                          OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(
                    height: 12,
                  ),

                  TextField(
                    controller:
                        _phoneCtrl,
                    enabled:
                        !anyBusy,
                    keyboardType:
                        TextInputType
                            .phone,
                    textInputAction:
                        TextInputAction
                            .done,
                    decoration:
                        const InputDecoration(
                      labelText:
                          'Phone (with country code, e.g. +91…)',
                      prefixIcon:
                          Icon(
                        Icons
                            .phone_outlined,
                      ),
                      border:
                          OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  SizedBox(
                    height: 52,
                    child:
                        FilledButton(
                      onPressed:
                          anyBusy
                              ? null
                              : _sendCode,
                      child: _busy
                          ? const SizedBox(
                              width:
                                  22,
                              height:
                                  22,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth:
                                    2,
                                color:
                                    Colors.white,
                              ),
                            )
                          : const Text(
                              'Send code',
                              style:
                                  TextStyle(
                                fontWeight:
                                    FontWeight
                                        .w700,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  const Row(
                    children: [
                      Expanded(
                        child:
                            Divider(),
                      ),

                      Padding(
                        padding:
                            EdgeInsets
                                .symmetric(
                          horizontal:
                              14,
                        ),
                        child: Text(
                          'OR',
                          style:
                              TextStyle(
                            color:
                                Colors.grey,
                            fontWeight:
                                FontWeight
                                    .w600,
                          ),
                        ),
                      ),

                      Expanded(
                        child:
                            Divider(),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 24,
                  ),

                  SizedBox(
                    height: 54,
                    child:
                        OutlinedButton
                            .icon(
                      onPressed:
                          anyBusy
                              ? null
                              : _continueDemo,
                      icon: _demoBusy
                          ? const SizedBox(
                              width:
                                  20,
                              height:
                                  20,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth:
                                    2,
                              ),
                            )
                          : const Icon(
                              Icons
                                  .shield_outlined,
                            ),
                      label:
                          const Text(
                        'Continue in Demo Mode',
                        style:
                            TextStyle(
                          fontWeight:
                              FontWeight
                                  .w700,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 12,
                  ),

                  const Text(
                    'Demo Mode skips SMS verification and is intended '
                    'for testing and portfolio demonstrations.',
                    textAlign:
                        TextAlign.center,
                    style:
                        TextStyle(
                      fontSize: 12,
                      color:
                          Colors.grey,
                    ),
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  const Text(
                    'The full Phone OTP login remains available above '
                    'for production use.',
                    textAlign:
                        TextAlign.center,
                    style:
                        TextStyle(
                      fontSize: 11,
                      color:
                          Colors.grey,
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller:
                        _codeCtrl,
                    enabled:
                        !_busy,
                    keyboardType:
                        TextInputType
                            .number,
                    maxLength: 6,
                    textInputAction:
                        TextInputAction
                            .done,
                    decoration:
                        const InputDecoration(
                      labelText:
                          'Enter the 6-digit code',
                      prefixIcon:
                          Icon(
                        Icons
                            .password_outlined,
                      ),
                      border:
                          OutlineInputBorder(),
                      counterText: '',
                    ),
                    onSubmitted:
                        (_) {
                      if (!_busy) {
                        _confirm();
                      }
                    },
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  SizedBox(
                    height: 52,
                    child:
                        FilledButton(
                      onPressed:
                          _busy
                              ? null
                              : _confirm,
                      child: _busy
                          ? const SizedBox(
                              width:
                                  22,
                              height:
                                  22,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth:
                                    2,
                                color:
                                    Colors.white,
                              ),
                            )
                          : const Text(
                              'Verify & continue',
                            ),
                    ),
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  TextButton(
                    onPressed:
                        _busy
                            ? null
                            : () {
                                setState(
                                  () {
                                    _verificationId =
                                        null;

                                    _codeCtrl
                                        .clear();

                                    _error =
                                        null;
                                  },
                                );
                              },
                    child:
                        const Text(
                      'Change number',
                    ),
                  ),
                ],

                if (_error != null) ...[
                  const SizedBox(
                    height: 18,
                  ),

                  Container(
                    padding:
                        const EdgeInsets
                            .all(
                      14,
                    ),
                    decoration:
                        BoxDecoration(
                      color:
                          Colors.red
                              .withOpacity(
                        0.08,
                      ),
                      borderRadius:
                          BorderRadius
                              .circular(
                        12,
                      ),
                      border:
                          Border.all(
                        color:
                            Colors.red
                                .withOpacity(
                          0.30,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        const Icon(
                          Icons
                              .error_outline,
                          color:
                              Colors.red,
                        ),

                        const SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child: Text(
                            _error!,
                            style:
                                const TextStyle(
                              color:
                                  Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}