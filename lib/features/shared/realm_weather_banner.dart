import 'package:flutter/material.dart';
import '../../core/models/device_location_result.dart';
import '../../core/models/realm_weather.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/glass_container.dart';

/// Compact live atmospheric oracle banner powered by Open-Meteo and device GPS.
///
/// Displays loading, error/retry, and live meteorological + RPG buff states
/// without breaking the Mystic Grove RPG visual hierarchy.
class RealmWeatherBanner extends StatelessWidget {
  const RealmWeatherBanner({
    super.key,
    required this.weather,
    required this.isLoading,
    required this.errorMessage,
    required this.isFetchingLocation,
    required this.locationResult,
    required this.onRefresh,
    required this.onSyncGps,
  });

  final RealmWeather? weather;
  final bool isLoading;
  final String? errorMessage;
  final bool isFetchingLocation;
  final DeviceLocationResult? locationResult;
  final VoidCallback onRefresh;
  final VoidCallback onSyncGps;

  @override
  Widget build(BuildContext context) {
    final bool hasError = errorMessage != null && weather == null;
    final bool gpsActive = locationResult?.isSuccess ?? false;

    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 11.0),
      borderRadius: AppDecorations.radiusMd,
      backgroundColor: AppColors.frostedSlate.withValues(alpha: 0.86),
      borderColor: hasError
          ? AppColors.rubyDanger.withValues(alpha: 0.55)
          : AppColors.mintAccent.withValues(alpha: 0.30),
      glowType: hasError ? GlassGlowType.none : GlassGlowType.mint,
      child: Row(
        children: <Widget>[
          // Left Icon Pod
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: hasError
                  ? AppColors.rubyDanger.withValues(alpha: 0.16)
                  : AppColors.mintAccent.withValues(alpha: 0.16),
              borderRadius: AppDecorations.borderRadiusSm,
              border: Border.all(
                color: hasError
                    ? AppColors.rubyDanger.withValues(alpha: 0.45)
                    : AppColors.mintAccent.withValues(alpha: 0.40),
              ),
            ),
            child: (isLoading || isFetchingLocation) && weather == null
                ? const Padding(
                    padding: EdgeInsets.all(10.0),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.0,
                      color: AppColors.mintAccent,
                    ),
                  )
                : Icon(
                    hasError
                        ? Icons.cloud_off_rounded
                        : (weather?.icon ?? Icons.nights_stay_rounded),
                    size: 20,
                    color: hasError
                        ? AppColors.errorSoft
                        : AppColors.mintAccent,
                  ),
          ),
          const SizedBox(width: 12),

          // Center Weather & Buff Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      hasError
                          ? 'ORACLE DISCONNECTED'
                          : (weather != null
                              ? '${weather!.conditionTitle.toUpperCase()} • ${weather!.formattedTemperature}'
                              : 'ATTUNING REALM ORACLE...'),
                      style: AppTypography.labelSm.copyWith(
                        color: hasError
                            ? AppColors.errorSoft
                            : AppColors.mintAccent,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (gpsActive) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.mintAccent.withValues(alpha: 0.18),
                          borderRadius: AppDecorations.borderRadiusPill,
                        ),
                        child: Text(
                          'GPS',
                          style: AppTypography.labelSm.copyWith(
                            fontSize: 8,
                            color: AppColors.mintAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  hasError
                      ? errorMessage!
                      : (weather != null
                          ? '${weather!.rpgBonusHint} (${weather!.formattedWind})'
                          : 'Fetching live Open-Meteo conditions for ${gpsActive ? "your GPS sector" : "Mist Lands"}...'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (errorMessage != null && weather != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    'Last refresh failed: $errorMessage',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.errorSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Right Actions: GPS Sync & Refresh
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Semantics(
                button: true,
                label: 'Use Device GPS for Weather',
                child: InkWell(
                  onTap: isFetchingLocation ? null : onSyncGps,
                  borderRadius: AppDecorations.borderRadiusSm,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: AppDecorations.iconButtonDecoration(
                      borderColor: gpsActive
                          ? AppColors.mintAccent.withValues(alpha: 0.65)
                          : null,
                    ),
                    child: isFetchingLocation
                        ? const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: AppColors.mintAccent,
                            ),
                          )
                        : Icon(
                            Icons.my_location_rounded,
                            size: 16,
                            color: gpsActive
                                ? AppColors.mintAccent
                                : AppColors.onSurfaceVariant,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Refresh Live Weather',
                child: InkWell(
                  onTap: isLoading ? null : onRefresh,
                  borderRadius: AppDecorations.borderRadiusSm,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: AppDecorations.iconButtonDecoration(),
                    child: isLoading
                        ? const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: AppColors.amberAccent,
                            ),
                          )
                        : Icon(
                            Icons.refresh_rounded,
                            size: 17,
                            color: hasError
                                ? AppColors.errorSoft
                                : AppColors.amberAccent,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
