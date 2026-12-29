///|
fn main {
  let index = @moonpine.Index::new("docs-demo", 2, @moonpine.Cosine)
  let written = index.upsert(Some("docs"), [
    @moonpine.Vector::new("architecture", [0.95, 0.05]),
    @moonpine.Vector::new("gardening", [0.05, 0.95]),
    @moonpine.Vector::new("vector-search", [0.9, 0.1]),
  ]) catch {
    error => {
      println(error.message())
      return
    }
  }
  println("upserted=" + written.to_string())
  let result = index.query(Some("docs"), [1.0, 0.0], 2) catch {
    error => {
      println(error.message())
      return
    }
  }
  println("namespace=" + result.ns_name)
  for item in result.matches {
    println(item.id + " " + item.score.to_string())
  }
}
