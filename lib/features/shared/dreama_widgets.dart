import 'package:flutter/material.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../core/theme/dreama_theme.dart';

/// Official Dreama brand mark using the bundled Dreama logo asset.
class DreamaBrandLogo extends StatelessWidget {
  const DreamaBrandLogo({super.key, this.size = 32, this.borderRadius = 8});

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/images/dreama_icon.png',
        key: const Key('dreama_brand_logo'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: 'Dreama logo',
      ),
    );
  }
}

/// Flat 1px-bordered selectable option row with >= 48px touch target.
class DreamaOptionTile extends StatelessWidget {
  const DreamaOptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.multiSelect = false,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final bool multiSelect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = multiSelect
        ? (selected ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp)
        : (selected ? Icons.radio_button_checked_sharp : Icons.radio_button_unchecked_sharp);

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DreamaRadius.standard),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? DreamaColors.duskIndigoTint : DreamaColors.surface,
            border: Border.all(
              color: selected ? DreamaColors.duskIndigo : DreamaColors.borderControl,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(DreamaRadius.standard),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DreamaColors.ink,
                        height: 1.35,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: DreamaColors.mutedText,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DreamaSpacing.md),
              Icon(
                icon,
                color: selected ? DreamaColors.duskIndigo : DreamaColors.borderControl,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Inline clinical error callout with optional retry CTA.
class DreamaErrorBanner extends StatelessWidget {
  const DreamaErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel,
  });

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DreamaSpacing.md),
      decoration: BoxDecoration(
        color: DreamaColors.emergencyAlertTint,
        border: Border.all(color: DreamaColors.emergencyAlert, width: 1),
        borderRadius: BorderRadius.circular(DreamaRadius.standard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_sharp, size: 20, color: DreamaColors.emergencyAlert),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: DreamaColors.ink,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (onRetry != null) ...[
            const SizedBox(height: DreamaSpacing.sm),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: DreamaColors.emergencyAlert,
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                retryLabel ?? 'Try again',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Calm informational callout box (flat, 1px line border).
class DreamaInfoNotice extends StatelessWidget {
  const DreamaInfoNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_sharp,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DreamaSpacing.md),
      decoration: BoxDecoration(
        color: DreamaColors.surfaceSubtle,
        border: Border.all(color: DreamaColors.line),
        borderRadius: BorderRadius.circular(DreamaRadius.standard),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: DreamaColors.ink),
          const SizedBox(width: DreamaSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                color: DreamaColors.ink,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sharp icon + text glucose status badge for Monitoring mode (never color alone).
class DreamaGlucoseStatusBadge extends StatelessWidget {
  const DreamaGlucoseStatusBadge({
    super.key,
    required this.flagged,
    required this.strings,
  });

  final String flagged;
  final DreamaStrings strings;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (flagged) {
      'low' => (DreamaColors.emergencyAlert, DreamaColors.onEmergencyAlert, Icons.arrow_downward_sharp),
      'very_high' => (DreamaColors.emergencyAlert, DreamaColors.onEmergencyAlert, Icons.warning_sharp),
      'high' => (DreamaColors.riskModerate, DreamaColors.onRiskModerate, Icons.arrow_upward_sharp),
      _ => (DreamaColors.riskLow, DreamaColors.onRiskLow, Icons.check_circle_sharp),
    };
    final label = strings.glucoseStatusLabel(flagged);

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(DreamaRadius.standard),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Consistent field label placed cleanly above inputs (never placeholder-only).
class DreamaFieldLabel extends StatelessWidget {
  const DreamaFieldLabel(this.text, {super.key, this.helper});

  final String text;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: DreamaColors.ink,
            height: 1.35,
          ),
        ),
        if (helper != null) ...[
          const SizedBox(height: 4),
          Text(
            helper!,
            style: const TextStyle(
              fontSize: 13,
              color: DreamaColors.mutedText,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: DreamaSpacing.sm),
      ],
    );
  }
}

/// Standard Dreama disclaimer footer text.
class DreamaDisclaimerText extends StatelessWidget {
  const DreamaDisclaimerText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        color: DreamaColors.mutedText,
        height: 1.45,
      ),
    );
  }
}
