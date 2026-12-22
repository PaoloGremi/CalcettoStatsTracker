/// Dove si è corso o camminato.
enum RunSurface {
  road('Strada'),
  trail('Sterrato'),
  track('Pista'),
  treadmill('Tapis roulant');

  const RunSurface(this.label);

  final String label;
}

/// Che corsa era (non si usa per la camminata).
enum RunKind {
  easy('Lenta'),
  long('Lunga'),
  intervals('Ripetute'),
  race('Gara');

  const RunKind(this.label);

  final String label;
}

/// Valori accettati, estremi compresi. Larghi: servono a fermare gli errori
/// di battitura, non a giudicare la prestazione.
abstract final class RunLimits {
  static const effort = (min: 1, max: 10);
  static const heartRate = (min: 30, max: 250);
  static const elevation = (min: 0, max: 10000);
  static const calories = (min: 1, max: 20000);
  static const cadence = (min: 30, max: 300);
  static const steps = (min: 1, max: 200000);
}

/// Dati facoltativi di una corsa o di una camminata.
class RunDetails {
  const RunDetails({
    this.kmPaces = const [],
    this.effort,
    this.surface,
    this.kind,
    this.avgHeartRate,
    this.maxHeartRate,
    this.elevationMeters,
    this.calories,
    this.cadence,
    this.steps,
  });

  /// Passo (secondi al km) di ogni tratto, vedi [stretchLengths]. Vuoto se
  /// l'uscita non è stata registrata chilometro per chilometro.
  final List<int> kmPaces;

  /// Fatica percepita, da 1 a 10.
  final int? effort;
  final RunSurface? surface;
  final RunKind? kind;
  final int? avgHeartRate;
  final int? maxHeartRate;
  final int? elevationMeters;
  final int? calories;

  /// Passi al minuto.
  final int? cadence;
  final int? steps;

  /// Contiene almeno un dato che di solito arriva da un tracker.
  bool get hasTrackerData =>
      avgHeartRate != null ||
      maxHeartRate != null ||
      elevationMeters != null ||
      calories != null ||
      cadence != null ||
      steps != null;
}

/// Lunghezza in km dei tratti di un'uscita: i chilometri interi più
/// l'eventuale resto. 5,2 km → cinque da 1 e uno da 0,2.
List<double> stretchLengths(double km) {
  if (!km.isFinite || km <= 0) return const [];
  final whole = (km + 1e-6).floor();
  final rest = km - whole;
  return [
    for (var i = 0; i < whole; i++) 1.0,
    // Sotto i 10 metri è solo un arrotondamento della distanza.
    if (rest >= 0.01 || whole == 0) rest,
  ];
}

/// Tempo totale di un'uscita dai passi dei suoi tratti.
int totalSecondsOf(List<int> kmPaces, double km) {
  final lengths = stretchLengths(km);
  var total = 0.0;
  for (var i = 0; i < lengths.length && i < kmPaces.length; i++) {
    total += kmPaces[i] * lengths[i];
  }
  return total.round();
}
