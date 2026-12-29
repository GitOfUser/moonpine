///|
/// Scoring metric declared by a Pinecone index.
pub(all) enum Metric {
  Cosine
  Euclidean
  DotProduct
}

///|
/// Parse a metric name exactly as the Pinecone API spells it
/// (`cosine`, `euclidean`, `dotproduct`).
pub fn Metric::parse(name : StringView) -> Metric? {
  match name.to_owned() {
    "cosine" => Some(Cosine)
    "euclidean" => Some(Euclidean)
    "dotproduct" => Some(DotProduct)
    _ => None
  }
}

///|
/// Wire name of the metric, suitable for request payloads.
pub fn Metric::wire_name(self : Metric) -> String {
  match self {
    Cosine => "cosine"
    Euclidean => "euclidean"
    DotProduct => "dotproduct"
  }
}

///|
/// Dot product over the overlapping prefix. Callers validate dimensions at the
/// request boundary instead of silently padding here.
pub fn dot(lhs : Array[Double], rhs : Array[Double]) -> Double {
  let n = if lhs.length() < rhs.length() {
    lhs.length()
  } else {
    rhs.length()
  }
  let mut acc = 0.0
  for i = 0; i < n; i = i + 1 {
    acc = acc + lhs[i] * rhs[i]
  }
  acc
}

///|
/// Square root by Newton-Raphson, so the library needs no platform-specific
/// math intrinsic and behaves identically on wasm, js and native.
fn sqrt_newton(x : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  let mut guess = x
  for i = 0; i < 80; i = i + 1 {
    guess = 0.5 * (guess + x / guess)
  }
  guess
}

///|
/// Euclidean (L2) norm of a vector.
pub fn norm(values : Array[Double]) -> Double {
  sqrt_newton(dot(values, values))
}

///|
/// Cosine similarity in `[-1, 1]`. A zero vector yields `0.0`.
pub fn cosine_similarity(lhs : Array[Double], rhs : Array[Double]) -> Double {
  let denominator = norm(lhs) * norm(rhs)
  if denominator == 0.0 {
    0.0
  } else {
    dot(lhs, rhs) / denominator
  }
}

///|
/// Euclidean distance between two vectors.
pub fn euclidean_distance(lhs : Array[Double], rhs : Array[Double]) -> Double {
  let n = if lhs.length() < rhs.length() {
    lhs.length()
  } else {
    rhs.length()
  }
  let mut acc = 0.0
  for i = 0; i < n; i = i + 1 {
    let delta = lhs[i] - rhs[i]
    acc = acc + delta * delta
  }
  sqrt_newton(acc)
}

///|
/// Higher-is-better score for a candidate under `self`, mirroring the ranking
/// Pinecone applies when it returns query matches.
pub fn Metric::score(
  self : Metric,
  query : Array[Double],
  candidate : Array[Double],
) -> Double {
  match self {
    Cosine => cosine_similarity(query, candidate)
    DotProduct => dot(query, candidate)
    Euclidean => 1.0 / (1.0 + euclidean_distance(query, candidate))
  }
}
