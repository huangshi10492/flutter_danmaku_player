class TrackInfo {
  final String id;
  final String language;
  final String title;
  final String? externalFilename;

  const TrackInfo({
    required this.id,
    this.language = '',
    this.title = '',
    this.externalFilename,
  });

  bool get isRealTrack => id != 'auto' && id != 'no';
}

class SubtitleStyle {
  final int fontSize;
  final bool primaryStyleOverride;
  final bool secondaryStyleOverride;
  final double primarySubScale;
  final double secondarySubScale;
  final int primarySubPos;
  final int secondarySubPos;

  const SubtitleStyle({
    this.fontSize = 50,
    this.primaryStyleOverride = false,
    this.secondaryStyleOverride = true,
    this.primarySubScale = 1.0,
    this.secondarySubScale = 1.0,
    this.primarySubPos = 100,
    this.secondarySubPos = 0,
  });

  factory SubtitleStyle.fromJson(Map<String, dynamic> json) {
    final rawFontSize = json['font_size'];
    final rawPrimaryOverride = json['primary_style_override'];
    final rawSecondaryOverride = json['secondary_style_override'];
    final rawPrimaryScale = json['primary_sub_scale'];
    final rawSecondaryScale = json['secondary_sub_scale'];
    final rawPrimaryPos = json['primary_sub_pos'];
    final rawSecondaryPos = json['secondary_sub_pos'];
    return SubtitleStyle(
      fontSize: rawFontSize is num ? rawFontSize.round() : 50,
      primaryStyleOverride: rawPrimaryOverride is bool
          ? rawPrimaryOverride
          : true,
      secondaryStyleOverride: rawSecondaryOverride is bool
          ? rawSecondaryOverride
          : true,
      primarySubScale: rawPrimaryScale is num
          ? rawPrimaryScale.toDouble()
          : 1.0,
      secondarySubScale: rawSecondaryScale is num
          ? rawSecondaryScale.toDouble()
          : 1.0,
      primarySubPos: rawPrimaryPos is num ? rawPrimaryPos.round() : 100,
      secondarySubPos: rawSecondaryPos is num ? rawSecondaryPos.round() : 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'font_size': fontSize,
    'primary_style_override': primaryStyleOverride,
    'secondary_style_override': secondaryStyleOverride,
    'primary_sub_scale': primarySubScale,
    'secondary_sub_scale': secondarySubScale,
    'primary_sub_pos': primarySubPos,
    'secondary_sub_pos': secondarySubPos,
  };

  SubtitleStyle copyWith({
    int? fontSize,
    bool? primaryStyleOverride,
    bool? secondaryStyleOverride,
    double? primarySubScale,
    double? secondarySubScale,
    int? primarySubPos,
    int? secondarySubPos,
  }) => SubtitleStyle(
    fontSize: fontSize ?? this.fontSize,
    primaryStyleOverride: primaryStyleOverride ?? this.primaryStyleOverride,
    secondaryStyleOverride:
        secondaryStyleOverride ?? this.secondaryStyleOverride,
    primarySubScale: primarySubScale ?? this.primarySubScale,
    secondarySubScale: secondarySubScale ?? this.secondarySubScale,
    primarySubPos: primarySubPos ?? this.primarySubPos,
    secondarySubPos: secondarySubPos ?? this.secondarySubPos,
  );
}
