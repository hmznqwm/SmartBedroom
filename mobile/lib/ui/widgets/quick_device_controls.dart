import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'fan_icon.dart';

class QuickDeviceControls extends StatelessWidget {
  final bool isLampOn;
  final bool isFanOn;
  final bool isFanAutomatic;
  final bool isLoading;
  final ValueChanged<String> onSendCommand;

  const QuickDeviceControls({
    super.key,
    required this.isLampOn,
    required this.isFanOn,
    required this.isFanAutomatic,
    required this.isLoading,
    required this.onSendCommand,
  });

  @override
  Widget build(BuildContext context) {
    final Color lampColor = isLampOn
        ? AppColors.amberBright
        : AppColors.slate400;
    final Color lampBg = isLampOn ? AppColors.amberLight : AppColors.slate50;
    final Color lampBorder = isLampOn
        ? AppColors.amberBorder
        : AppColors.slate200;
    final String lampLabel = isLampOn ? 'Lampu Menyala' : 'Lampu Mati';

    final Color fanColor = isFanOn ? AppColors.blue : AppColors.slate400;
    final Color fanBg = isFanOn ? AppColors.blueSoft : AppColors.slate50;
    final Color fanBorder = isFanOn
        ? AppColors.blueBorder
        : AppColors.slate200;
    final String fanLabel = isFanAutomatic
        ? 'Kipas Otomatis'
        : (isFanOn ? 'Kipas On' : 'Kipas Off');
    final String nextMode = isFanAutomatic
        ? 'Off'
        : (isFanOn ? 'Otomatis' : 'On');
    final String nextCommand = isFanAutomatic
        ? '/off'
        : (isFanOn ? '/auto' : '/on');
    final String fanSubtitle = isFanAutomatic
        ? (isFanOn ? 'Sedang menyala' : 'Sedang mati')
        : 'Tekan untuk $nextMode';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'KONTROL PERANGKAT',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate500,
                  letterSpacing: 0.6,
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.navy,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _DeviceControlTile(
                    icon: Icon(
                      isLampOn
                          ? Icons.lightbulb_rounded
                          : Icons.lightbulb_outline_rounded,
                      size: 26,
                      color: lampColor,
                    ),
                    title: lampLabel,
                    subtitle: isLampOn ? 'Tekan: Matikan' : 'Tekan: Nyalakan',
                    accentColor: lampColor,
                    bgColor: lampBg,
                    borderColor: lampBorder,
                    onTap: isLoading
                        ? null
                        : () => onSendCommand(
                            isLampOn ? '/lamp_off' : '/lamp_on',
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DeviceControlTile(
                    icon: FanIcon(size: 26, color: fanColor),
                    title: fanLabel,
                    subtitle: fanSubtitle,
                    accentColor: fanColor,
                    bgColor: fanBg,
                    borderColor: fanBorder,
                    onTap: isLoading ? null : () => onSendCommand(nextCommand),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceControlTile extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color bgColor;
  final Color borderColor;
  final VoidCallback? onTap;

  const _DeviceControlTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.bgColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: AppColors.slate400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
