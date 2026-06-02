import 'package:flutter/material.dart';

import '../widgets/intelli_task_brand.dart';

class IntelliTaskSplashPage extends StatelessWidget {
  const IntelliTaskSplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    const authPrimary = Color(0xFF3F68FF);
    const authSecondary = Color(0xFF47D8FF);
    const authGlow = Color(0xFF7B6BFF);
    const authBackground = Color(0xFF050916);
    const authBackgroundSoft = Color(0xFF0C1222);
    const authText = Color(0xFFF7F9FF);
    const authMuted = Color(0xFF96A3C6);

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF040713), authBackground, authBackgroundSoft],
                stops: [0.0, 0.48, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Positioned(
            top: -90,
            left: -80,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: authPrimary.withValues(alpha: 0.14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x553F68FF),
                    blurRadius: 120,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            right: -70,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: authSecondary.withValues(alpha: 0.12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x5547D8FF),
                    blurRadius: 120,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 42,
            left: -22,
            child: Transform.rotate(
              angle: -0.78,
              child: Container(
                width: 74,
                height: 170,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    colors: [
                      authSecondary.withValues(alpha: 0.95),
                      authGlow.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 52,
            right: -18,
            child: Transform.rotate(
              angle: 0.82,
              child: Container(
                width: 86,
                height: 188,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: LinearGradient(
                    colors: [
                      authPrimary.withValues(alpha: 0.95),
                      authSecondary.withValues(alpha: 0.78),
                      Colors.transparent,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.03),
                      Colors.transparent,
                      Colors.white.withValues(alpha: 0.02),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const IntelliTaskBrand(large: true, centered: true),
                  const SizedBox(height: 18),
                  Text(
                    'IntelliTask',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: authText,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Loading...',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: authMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

