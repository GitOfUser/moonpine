///|
/// One namespace: records keyed by id. `Map` has reference semantics, so the
/// index stays usable through an immutable binding.
pub(all) struct Namespace {
  vectors : Map[String, Array[Double]]
}

///|
/// An offline, in-memory stand-in for a Pinecone index. It reproduces the data
/// plane semantics the public API documents: upsert overwrites by id, query
/// ranks by the index metric, and delete is idempotent.
pub(all) struct Index {
  name : String
  dimension : Int32
  metric : Metric
  spaces : Map[String, Namespace]
}

///|
/// Create an empty simulated index.
pub fn Index::new(name : String, dimension : Int32, metric : Metric) -> Index {
  { name: name, dimension: dimension, metric: metric, spaces: Map([]) }
}

///|
/// Fetch a namespace, creating it on first write. Reads never create one.
fn Index::space_for_write(self : Index, space : String) -> Namespace {
  match self.spaces.get(space) {
    Some(existing) => existing
    None => {
      let created : Namespace = { vectors: Map([]) }
      self.spaces.set(space, created)
      created
    }
  }
}

///|
/// A higher score ranks first; ties break on id so the ordering is reproducible
/// on every backend.
fn match_before(lhs : Match, rhs : Match) -> Bool {
  if lhs.score > rhs.score {
    true
  } else if lhs.score < rhs.score {
    false
  } else {
    lhs.id.compare(rhs.id) < 0
  }
}

///|
/// Upsert records. An existing id is overwritten. Every vector is validated
/// before anything is written, so a bad batch leaves the namespace untouched.
pub fn Index::upsert(
  self : Index,
  target : String?,
  vectors : Array[Vector],
) -> Int32 raise ApiError {
  for vector in vectors {
    ensure_dimension(self.dimension, vector.values.length())
  }
  let ns = self.space_for_write(resolve_namespace(target))
  for vector in vectors {
    ns.vectors.set(vector.id, vector.values)
  }
  vectors.length()
}

///|
/// Rank the records of a namespace by the index metric and return the top
/// `top_k`, the way a query response lists its matches.
pub fn Index::query(
  self : Index,
  target : String?,
  values : Array[Double],
  top_k : Int32,
) -> QueryResult raise ApiError {
  ensure_dimension(self.dimension, values.length())
  let space = resolve_namespace(target)
  let matches : Array[Match] = []
  match self.spaces.get(space) {
    Some(ns) =>
      ns.vectors.each(fn(id, stored) {
        matches.push({ id: id, score: self.metric.score(values, stored) })
      })
    None => ()
  }
  matches.sort_by(fn(lhs, rhs) {
    if match_before(lhs, rhs) {
      -1
    } else if match_before(rhs, lhs) {
      1
    } else {
      0
    }
  })
  let available = matches.length()
  let limit = if top_k < available { top_k } else { available }
  let ranked : Array[Match] = []
  let mut i = 0
  while i < limit {
    ranked.push(matches[i])
    i = i + 1
  }
  { ns_name: space, matches: ranked }
}

///|
/// Look up one record by id.
pub fn Index::fetch(self : Index, target : String?, id : String) -> Vector? {
  match self.spaces.get(resolve_namespace(target)) {
    Some(ns) =>
      match ns.vectors.get(id) {
        Some(values) => Some({ id: id, values: values })
        None => None
      }
    None => None
  }
}

///|
/// Delete a record. Deleting an absent id is a no-op, as in the real service.
pub fn Index::delete(self : Index, target : String?, id : String) -> Bool {
  match self.spaces.get(resolve_namespace(target)) {
    Some(ns) =>
      match ns.vectors.remove_and_get(id) {
        Some(_) => true
        None => false
      }
    None => false
  }
}

///|
/// Number of records in a namespace.
pub fn Index::count(self : Index, target : String?) -> Int32 {
  match self.spaces.get(resolve_namespace(target)) {
    Some(ns) => ns.vectors.length()
    None => 0
  }
}

///|
/// Record ids in a namespace, sorted, mirroring the order `GET /vectors/list`
/// promises.
pub fn Index::list_ids(self : Index, target : String?) -> Array[String] {
  let ids : Array[String] = []
  match self.spaces.get(resolve_namespace(target)) {
    Some(ns) => ns.vectors.each(fn(id, _) { ids.push(id) })
    None => ()
  }
  ids.sort()
  ids
}

///|
/// Namespace names present in the index, sorted.
pub fn Index::space_names(self : Index) -> Array[String] {
  let names : Array[String] = []
  self.spaces.each(fn(name, _) { names.push(name) })
  names.sort()
  names
}
