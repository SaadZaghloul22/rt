/// Exact fraction (always reduced, positive denominator).
class Frac implements Comparable<Frac> {
  final int n, d;
  const Frac._(this.n, this.d);

  factory Frac(int n, [int d = 1]) {
    if (d == 0) throw ArgumentError('zero denominator');
    if (d < 0) {
      n = -n;
      d = -d;
    }
    final g = gcd(n.abs(), d);
    return Frac._(n ~/ (g == 0 ? 1 : g), d ~/ (g == 0 ? 1 : g));
  }

  static const zero = Frac._(0, 1);
  static const one = Frac._(1, 1);

  static int gcd(int a, int b) {
    while (b != 0) {
      final t = a % b;
      a = b;
      b = t;
    }
    return a == 0 ? 1 : a;
  }

  static int lcm(int a, int b) => a ~/ gcd(a, b) * b;

  Frac operator +(Frac o) => Frac(n * o.d + o.n * d, d * o.d);
  Frac operator -(Frac o) => Frac(n * o.d - o.n * d, d * o.d);
  Frac operator *(Frac o) => Frac(n * o.n, d * o.d);
  Frac operator /(Frac o) => Frac(n * o.d, d * o.n);
  Frac times(int k) => Frac(n * k, d);
  Frac over(int k) => Frac(n, d * k);

  bool get isZero => n == 0;
  bool get isNegative => n < 0;
  double get value => n / d;

  bool operator <(Frac o) => compareTo(o) < 0;
  bool operator >(Frac o) => compareTo(o) > 0;
  bool operator <=(Frac o) => compareTo(o) <= 0;
  bool operator >=(Frac o) => compareTo(o) >= 0;

  static Frac max(Frac a, Frac b) => a >= b ? a : b;
  static Frac min(Frac a, Frac b) => a <= b ? a : b;

  @override
  int compareTo(Frac o) => (n * o.d).compareTo(o.n * d);

  @override
  bool operator ==(Object o) => o is Frac && o.n == n && o.d == d;

  @override
  int get hashCode => Object.hash(n, d);

  @override
  String toString() => d == 1 ? '$n' : '$n/$d';
}
