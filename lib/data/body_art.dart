import 'body_svg.dart';
import 'body_svg_female.dart';

/// One body silhouette: base shapes plus the muscle regions that get tinted.
/// Ported from GymMane 2.7.0 (`lib/catalog/body_art.dart`).
class BodyArt {
  const BodyArt(
    this.id,
    this.base,
    this.lite,
    this.fills, {
    this.head = const <String>[],
    this.headInner = const <String>[],
    this.headCut = 0,
  });

  final String id;
  final List<String> base;
  final List<String> lite;
  final Map<String, List<String>> fills;
  final List<String> head;
  final List<String> headInner;
  final double headCut;
}

const BodyArt maleBody = BodyArt('m', bodyBaseMain, bodyBaseLite, muscleFills);

const BodyArt femaleBody = BodyArt(
  'f',
  femaleBaseMain,
  femaleBaseLite,
  femaleFills,
  head: femaleHead,
  headInner: femaleHeadInner,
  headCut: femaleHeadCut,
);

BodyArt bodyArtFor(String sex) => sex == 'female' ? femaleBody : maleBody;
