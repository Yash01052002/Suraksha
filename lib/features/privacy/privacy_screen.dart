import 'package:flutter/material.dart';

import '../../core/services/account_service.dart';

/// Privacy & data controls.
///
/// Explains:
/// - what information Suraksha stores
/// - when location is used
/// - how emergency information is shared
/// - user privacy rights
/// - account/data deletion
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({
    super.key,
    this.accountService,
  });

  final AccountService? accountService;

  @override
  State<PrivacyScreen> createState() =>
      _PrivacyScreenState();
}

class _PrivacyScreenState
    extends State<PrivacyScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Privacy & data',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // =====================================================
          // WHAT WE STORE
          // =====================================================

          Text(
            'What we store',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  fontWeight:
                      FontWeight.w800,
                ),
          ),

          const SizedBox(height: 12),

          const Text(
            '• Your name and phone number '
            '(to identify you and your guardians).\n\n'
            '• Your trusted contacts.\n\n'
            '• Location while an SOS, monitored journey, '
            'or live-location share is active.\n\n'
            '• Community safety reports you submit. '
            'Reports are shown pseudonymously to other users.\n\n'
            '• Optional audio/photo evidence captured during '
            'an SOS when evidence recording is enabled.',
          ),

          const SizedBox(height: 18),

          const Text(
            'Emergency location and related safety information '
            'are shared only when a safety feature requires it. '
            'Guardian tracking links are designed to expose only '
            'the information required for the active safety session.',
          ),

          const SizedBox(height: 30),

          // =====================================================
          // YOUR RIGHTS
          // =====================================================

          Text(
            'Your rights',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  fontWeight:
                      FontWeight.w800,
                ),
          ),

          const SizedBox(height: 12),

          const Text(
            'You can stop live sharing, resolve an SOS, '
            'remove trusted contacts, disable protection features, '
            'and delete your account and associated data.\n\n'
            'Account deletion is permanent and cannot be undone.',
          ),

          const SizedBox(height: 30),

          // =====================================================
          // PRIVACY POLICY
          // =====================================================

          FilledButton.tonalIcon(
            icon: const Icon(
              Icons.description_outlined,
            ),
            label: const Text(
              'Read the full privacy policy',
            ),
            onPressed: _openPrivacyPolicy,
          ),

          const SizedBox(height: 12),

          // =====================================================
          // DELETE ACCOUNT
          // =====================================================

          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor:
                  Colors.red.shade700,
              foregroundColor:
                  Colors.white,
              padding:
                  const EdgeInsets.symmetric(
                vertical: 14,
              ),
            ),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                        CircularProgressIndicator(
                      color:
                          Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(
                    Icons.delete_forever,
                  ),
            label: Text(
              _busy
                  ? 'Deleting...'
                  : 'Delete my account & data',
            ),
            onPressed:
                _busy ? null : _confirmDelete,
          ),

          const SizedBox(height: 18),

          const Text(
            'Suraksha is a safety-assistance application. '
            'It should not be treated as a replacement for '
            'emergency services, police, medical care, or other '
            'professional emergency assistance.',
            textAlign:
                TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FULL PRIVACY POLICY
  // ============================================================

  void _openPrivacyPolicy() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            const _FullPrivacyPolicyScreen(),
      ),
    );
  }

  // ============================================================
  // DELETE ACCOUNT
  // ============================================================

  Future<void> _confirmDelete() async {
    final ok =
        await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          icon: Icon(
            Icons.warning_amber_rounded,
            color:
                Colors.red.shade700,
            size: 42,
          ),
          title: const Text(
            'Delete everything?',
          ),
          content: const Text(
            'This permanently deletes your account '
            'and associated data.\n\n'
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  ctx,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              style:
                  FilledButton.styleFrom(
                backgroundColor:
                    Colors.red.shade700,
                foregroundColor:
                    Colors.white,
              ),
              onPressed: () {
                Navigator.pop(
                  ctx,
                  true,
                );
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (ok != true) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await (
        widget.accountService ??
            AccountService()
      ).deleteAccountAndData();

      // Authentication state should return the user
      // to the login/onboarding screen after deletion.
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _busy = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Could not delete account: $e',
          ),
        ),
      );
    }
  }
}

// ============================================================
// FULL PRIVACY POLICY SCREEN
// ============================================================

class _FullPrivacyPolicyScreen
    extends StatelessWidget {
  const _FullPrivacyPolicyScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Privacy Policy',
        ),
      ),
      body: ListView(
        padding:
            const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          40,
        ),
        children: const [
          _PolicyTitle(
            'Suraksha Privacy Policy',
          ),

          SizedBox(height: 8),

          Text(
            'Last updated: 11 August 2026',
            style: TextStyle(
              color: Colors.grey,
            ),
          ),

          SizedBox(height: 28),

          _PolicySection(
            title: '1. About Suraksha',
            body:
                'Suraksha is a personal safety application designed '
                'to help users contact trusted guardians, share live '
                'location, trigger emergency alerts, monitor journeys, '
                'and view or submit community safety reports.',
          ),

          _PolicySection(
            title: '2. Information we collect',
            body:
                'Depending on the features you use, Suraksha may process '
                'your profile information, phone number, trusted contacts, '
                'location information, SOS events, journey information, '
                'live-share sessions, community safety reports, device '
                'battery information, guardian responses, and optional '
                'emergency evidence.',
          ),

          _PolicySection(
            title: '3. Location information',
            body:
                'Location may be used when you activate an SOS, start '
                'live-location sharing, use monitored journey features, '
                'open location-based safety tools, or explicitly request '
                'your current location. Location is used to provide the '
                'feature you requested and emergency assistance information.',
          ),

          _PolicySection(
            title: '4. Trusted contacts',
            body:
                'Trusted contacts are selected by you. Their names and '
                'phone numbers may be stored so Suraksha can notify them '
                'during emergency or safety-sharing workflows. You can '
                'remove or reorder trusted contacts from the app.',
          ),

          _PolicySection(
            title: '5. Emergency SOS information',
            body:
                'When an SOS is activated, Suraksha may create an emergency '
                'event containing information such as trigger type, time, '
                'location, battery percentage, live tracking information, '
                'and guardian acknowledgements.',
          ),

          _PolicySection(
            title: '6. Live-location sharing',
            body:
                'When you voluntarily start live-location sharing, Suraksha '
                'may continuously update your position during the active '
                'session. Sharing ends when you stop the session or when '
                'the configured sharing duration expires.',
          ),

          _PolicySection(
            title: '7. Journey monitoring',
            body:
                'The Get Me There Safely feature stores a temporary arrival '
                'deadline. If you do not confirm arrival before the deadline, '
                'Suraksha may automatically activate the configured '
                'emergency workflow.',
          ),

          _PolicySection(
            title: '8. Community safety reports',
            body:
                'Community reports may include a location, safety category, '
                'optional note, and internal reporter identifier. Reports '
                'are intended to be displayed pseudonymously to other users. '
                'Reporter identifiers may be retained for moderation and '
                'abuse prevention.',
          ),

          _PolicySection(
            title: '9. Audio and media evidence',
            body:
                'If emergency evidence recording is enabled and supported '
                'by the configured backend services, Suraksha may capture '
                'audio or other media during an SOS. Evidence features '
                'require the relevant device permissions. Evidence is not '
                'intended to be recorded when the feature is disabled.',
          ),

          _PolicySection(
            title: '10. Microphone and voice trigger',
            body:
                'Voice-trigger functionality may require microphone access. '
                'When implemented using on-device recognition, microphone '
                'input is analysed to detect the configured emergency wake '
                'phrase. Voice-trigger functionality can be disabled from '
                'the application settings.',
          ),

          _PolicySection(
            title: '11. How information is shared',
            body:
                'Safety information may be shared with trusted guardians '
                'when you activate features that require guardian access. '
                'Suraksha aims to share only the information needed for the '
                'active safety session.',
          ),

          _PolicySection(
            title: '12. Data security',
            body:
                'Suraksha uses application and backend access controls to '
                'reduce unauthorized access to stored information. However, '
                'no internet-connected system can guarantee absolute security.',
          ),

          _PolicySection(
            title: '13. Data retention',
            body:
                'Safety records may remain available until they are deleted '
                'according to application functionality or backend retention '
                'rules. Temporary live-sharing information may expire after '
                'the associated sharing session.',
          ),

          _PolicySection(
            title: '14. Your controls',
            body:
                'You may disable protection features, stop live location '
                'sharing, resolve emergency events, remove trusted contacts, '
                'manage device permissions, and request account deletion.',
          ),

          _PolicySection(
            title: '15. Account deletion',
            body:
                'The Delete My Account & Data feature is intended to '
                'permanently remove the user account and associated data '
                'supported by the configured backend deletion service.',
          ),

          _PolicySection(
            title: '16. Emergency services disclaimer',
            body:
                'Suraksha is a safety-assistance tool and is not a guaranteed '
                'emergency-response service. It does not replace police, '
                'ambulance, fire services, medical professionals, or other '
                'official emergency services.',
          ),

          _PolicySection(
            title: '17. Changes to this policy',
            body:
                'This privacy policy may be updated as Suraksha features, '
                'storage systems, and safety services evolve.',
          ),

          SizedBox(height: 20),

          Divider(),

          SizedBox(height: 18),

          Text(
            'By using Suraksha, you acknowledge that safety features '
            'depend on factors including device permissions, GPS availability, '
            'network connectivity, backend availability, and guardian response.',
            style: TextStyle(
              fontStyle:
                  FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PRIVACY POLICY COMPONENTS
// ============================================================

class _PolicyTitle
    extends StatelessWidget {
  const _PolicyTitle(
    this.text,
  );

  final String text;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Text(
      text,
      style:
          Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(
                fontWeight:
                    FontWeight.w900,
              ),
    );
  }
}

class _PolicySection
    extends StatelessWidget {
  const _PolicySection({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 24,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style:
                Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(
                      fontWeight:
                          FontWeight
                              .w800,
                    ),
          ),

          const SizedBox(
            height: 8,
          ),

          Text(
            body,
            style: const TextStyle(
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}