import 'package:freezed_annotation/freezed_annotation.dart';

part 'beauty_profile.freezed.dart';
part 'beauty_profile.g.dart';

@freezed
class BeautyProfile with _$BeautyProfile {
  const factory BeautyProfile({
    String? userId,
    required String skinTone,
    required String skinType,
    required String preferredStyle,
    DateTime? createdAt,
  }) = _BeautyProfile;

  factory BeautyProfile.fromJson(Map<String, dynamic> json) => _$BeautyProfileFromJson(json);
}
