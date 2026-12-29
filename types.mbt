///|
/// A record stored in a namespace: a caller-supplied id plus a dense vector.
pub(all) struct Vector {
  id : String
  values : Array[Double]
}

///|
/// Build a record. Dimension checking happens at the index boundary.
pub fn Vector::new(id : String, values : Array[Double]) -> Vector {
  { id: id, values: values }
}

///|
/// One scored hit returned by a query.
pub(all) struct Match {
  id : String
  score : Double
}

///|
/// The result of a query, mirroring the shape Pinecone returns: the namespace
/// that served the request plus the ranked matches.
pub(all) struct QueryResult {
  ns_name : String
  matches : Array[Match]
}

///|
/// The default namespace name used when a request omits one.
pub let default_namespace : String = "__default__"

///|
/// Normalise an optional namespace argument to the name Pinecone actually serves.
pub fn resolve_namespace(target : String?) -> String {
  match target {
    Some(name) => if name == "" { default_namespace } else { name }
    None => default_namespace
  }
}
