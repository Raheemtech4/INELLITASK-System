import 'package:flutter/material.dart';

class FirebaseUnavailablePage extends StatelessWidget {
  const FirebaseUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) {
    const authText = Color(0xFFF7F9FF);
    const authMuted = Color(0xFF96A3C6);
    const authPrimary = Color(0xFF3F68FF);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF040713), Color(0xFF050916), Color(0xFF0C1222)],
            stops: [0.0, 0.48, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF11182A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF25304B)),
                    boxShadow: [
                      BoxShadow(
                        color: authPrimary.withValues(alpha: 0.18),
                        blurRadius: 36,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Desktop setup needed',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: authText,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Firebase is not configured for this desktop build yet, so authentication is unavailable.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: authMuted, height: 1.45),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Run flutterfire configure and then restart the app.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: authText,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
