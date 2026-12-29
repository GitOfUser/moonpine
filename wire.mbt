///|
/// Encode a `POST /vectors/upsert` body. The namespace is always emitted, so a
/// caller that names the default namespace addresses it explicitly.
pub fn build_upsert_body(space : String, vectors : Array[Vector]) -> String {
  let records : Array[@json.Json] = []
  for vector in vectors {
    let values : Array[@json.Json] = []
    for value in vector.values {
      values.push(@json.Json::number(value))
    }
    let record : Map[String, @json.Json] = Map([])
    record.set("id", @json.Json::string(vector.id))
    record.set("values", @json.Json::array(values))
    records.push(@json.Json::object(record))
  }
  let root : Map[String, @json.Json] = Map([])
  root.set("vectors", @json.Json::array(records))
  root.set("namespace", @json.Json::string(space))
  @json.Json::object(root).stringify()
}

///|
/// Encode a `POST /query` body.
pub fn build_query_body(
  space : String,
  values : Array[Double],
  top_k : Int32,
) -> String {
  let raw : Array[@json.Json] = []
  for value in values {
    raw.push(@json.Json::number(value))
  }
  let root : Map[String, @json.Json] = Map([])
  root.set("vector", @json.Json::array(raw))
  root.set("topK", @json.Json::number(top_k.to_double()))
  root.set("namespace", @json.Json::string(space))
  root.set("includeValues", @json.Json::boolean(false))
  @json.Json::object(root).stringify()
}

///|
/// Interpret a JSON value as an object.
fn as_object(json : @json.Json) -> Map[String, @json.Json] raise ApiError {
  match json {
    @json.Object(fields) => fields
    _ => raise Decode("expected a JSON object")
  }
}

///|
/// Interpret a JSON value as an array.
fn as_array(json : @json.Json) -> Array[@json.Json] raise ApiError {
  match json {
    @json.Array(items) => items
    _ => raise Decode("expected a JSON array")
  }
}

///|
/// Interpret a JSON value as a string.
fn as_string(json : @json.Json) -> String raise ApiError {
  match json {
    @json.String(text) => text
    _ => raise Decode("expected a JSON string")
  }
}

///|
/// Interpret a JSON value as a number.
fn as_number(json : @json.Json) -> Double raise ApiError {
  match json {
    @json.Number(value, ..) => value
    _ => raise Decode("expected a JSON number")
  }
}

///|
/// Read a required object member.
fn required_field(fields : Map[String, @json.Json], name : String) -> @json.Json raise ApiError {
  match fields.get(name) {
    Some(value) => value
    None => raise Decode("missing field: " + name)
  }
}

///|
/// Decode a `POST /query` response body. Unknown members are ignored, because
/// the API documents that clients must tolerate additive changes.
pub fn parse_query_response(body : String) -> QueryResult raise ApiError {
  let parsed = @json.parse(body) catch {
    _ => raise Decode("invalid JSON body")
  }
  let fields = as_object(parsed)
  let raw_matches = as_array(required_field(fields, "matches"))
  let matches : Array[Match] = []
  for item in raw_matches {
    let record = as_object(item)
    matches.push(
      { id: as_string(required_field(record, "id")), score: as_number(required_field(record, "score")) },
    )
  }
  let space = match fields.get("namespace") {
    Some(value) =>
      match value {
        @json.String(name) => name
        _ => default_namespace
      }
    None => default_namespace
  }
  { ns_name: space, matches: matches }
}

///|
/// Decode a `POST /vectors/upsert` response body into the number of records the
/// service reports as written.
pub fn parse_upsert_response(body : String) -> Int32 raise ApiError {
  let parsed = @json.parse(body) catch {
    _ => raise Decode("invalid JSON body")
  }
  let fields = as_object(parsed)
  as_number(required_field(fields, "upsertedCount")).to_int()
}

///|
/// Turn an HTTP status plus body into the matching error. A 404 becomes
/// `NotFound`, because every caller treats a missing index or record alike.
pub fn classify_http_error(status : Int32, body : String) -> ApiError {
  if status == 404 {
    NotFound(body)
  } else {
    Http(status, body)
  }
}

///|
/// Wrap a transport level failure (DNS, TLS, socket) in the library error.
pub fn transport_error(detail : String) -> ApiError {
  Transport(detail)
}

///|
/// Reject operations this client does not implement yet instead of sending a
/// request with the wrong shape. The Documents API and the legacy Records API
/// are the current gaps.
pub fn check_operation(op : String) -> Unit raise ApiError {
  match op {
    "upsert" | "query" | "fetch" | "delete" | "list" | "describe_index_stats" => ()
    _ => raise Unsupported(op)
  }
}

