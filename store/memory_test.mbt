///|
fn tuple(object : String, relation : String, user : String) -> @fga.Tuple {
  @fga.Tuple::{ object, relation, user, condition: None, }
}

///|
test "memory store write read delete" {
  let store = @store.MemoryStore::new()
  inspect(
    store.write(tuple("document:1", "viewer", "user:alice")),
    content="true",
  )
  inspect(
    store.write(tuple("document:1", "viewer", "user:alice")),
    content="false",
  )
  inspect(
    store.write(tuple("document:1", "editor", "user:bob")),
    content="true",
  )
  inspect(store.length(), content="2")
  inspect(store.read("document:1", "viewer").length(), content="1")
  inspect(store.read_by_user("user:alice").length(), content="1")
  inspect(
    store.delete(tuple("document:1", "viewer", "user:alice")),
    content="true",
  )
  inspect(
    store.delete(tuple("document:1", "viewer", "user:alice")),
    content="false",
  )
  inspect(store.length(), content="1")
  inspect(store.read("document:1", "viewer").length(), content="0")
  inspect(store.read_by_user("user:alice").length(), content="0")
}

///|
test "memory store indexes and usersets" {
  let store = @store.MemoryStore::new()
  let _ = store.write(tuple("document:1", "viewer", "group:eng#member"))
  let _ = store.write(tuple("document:2", "viewer", "user:alice"))
  let _ = store.write(tuple("folder:1", "viewer", "user:alice"))
  inspect(
    store.all_objects("document").join(","),
    content="document:1,document:2",
  )
  inspect(store.all_objects("folder").join(","), content="folder:1")
  inspect(store.all_users().join(","), content="group:eng#member,user:alice")
  inspect(store.read_userset("document:1", "viewer").length(), content="1")
  inspect(store.read_userset("document:2", "viewer").length(), content="0")
}

///|
test "conditional tuples are distinct" {
  let store = @store.MemoryStore::new()
  let base = tuple("document:1", "viewer", "user:alice")
  let conditioned = @fga.Tuple::{
    object: "document:1",
    relation: "viewer",
    user: "user:alice",
    condition: Some(@fga.TupleCondition::{ name: "is_ok", context: Map([]), }),
  }
  inspect(store.write(base), content="true")
  inspect(store.write(conditioned), content="true")
  inspect(store.length(), content="2")
}

///|
test "contextual store overlays tuples" {
  let base = @store.MemoryStore::new()
  let _ = base.write(tuple("document:1", "viewer", "user:alice"))
  let contextual = @store.ContextualStore::from_store(base, [
    tuple("document:1", "viewer", "user:bob"),
  ])
  let reader = contextual as &@fga.TupleReader
  inspect(reader.read("document:1", "viewer").length(), content="2")
  inspect(reader.all_users().join(","), content="user:bob,user:alice")
}

///|
test "object type index tracks last deletion clear and reinsertion" {
  let store = @store.MemoryStore::new()
  let a = tuple("document:a", "viewer", "user:a")
  let b = tuple("document:a", "editor", "user:b")
  let c = tuple("document:c", "viewer", "user:c")
  let _ = store.write_all([a, b, c, tuple("group:g", "member", "user:a")])
  assert_eq(store.all_objects("document"), ["document:a", "document:c"])
  let returned = store.all_objects("document")
  returned.clear()
  assert_eq(store.all_objects("document").length(), 2)
  assert_true(store.delete(a))
  assert_eq(store.all_objects("document").length(), 2)
  assert_true(store.delete(b))
  assert_eq(store.all_objects("document"), ["document:c"])
  assert_true(store.write(a))
  assert_eq(store.all_objects("document"), ["document:c", "document:a"])
  store.clear()
  assert_eq(store.all_objects("document").length(), 0)
  assert_true(store.write(a))
  assert_eq(store.all_objects("document"), ["document:a"])
}

///|
test "list reader combines distinct conditional bindings without mutating base" {
  let base = @store.MemoryStore::new()
  let t = tuple("document:1", "viewer", "user:a")
  let stored = @fga.Tuple::{
    ..t,
    condition: Some(@fga.TupleCondition::{
      name: "enabled",
      context: Map([("ok", @fga.VBool(true))]),
    }),
  }
  let overlay = @fga.Tuple::{
    ..t,
    condition: Some(@fga.TupleCondition::{
      name: "enabled",
      context: Map([("ok", @fga.VBool(false))]),
    }),
  }
  let _ = base.write(stored)
  let shadow = @store.ContextualStore::new(base as &@fga.TupleReader, [overlay])
  let combined = @store.ContextualStore::new(
    base as &@fga.TupleReader,
    [overlay],
    shadow=false,
  )
  assert_eq(shadow.read("document:1", "viewer").length(), 1)
  let rows = combined.read("document:1", "viewer")
  assert_eq(rows.length(), 2)
  assert_true(
    rows[0].condition.unwrap().context.get("ok") is Some(@fga.VBool(false)),
  )
  assert_true(
    rows[1].condition.unwrap().context.get("ok") is Some(@fga.VBool(true)),
  )
  rows.clear()
  assert_eq(combined.read("document:1", "viewer").length(), 2)
  assert_eq(base.length(), 1)
}

///|
test "bulk deletion preserves insertion order across each reader index" {
  let store = @store.MemoryStore::new()
  let a1 = tuple("doc:a", "reader", "group:x#member")
  let b = tuple("doc:b", "reader", "user:b")
  let a2 = tuple("doc:a", "writer", "user:b")
  let c = tuple("doc:c", "writer", "user:b")
  let f = tuple("folder:f", "reader", "user:z")
  let binding = @fga.Tuple::{
    ..a1,
    condition: Some(@fga.TupleCondition::{ name: "label", context: Map([]), }),
  }
  let rows = [a1, b, a2, c, f, binding]
  assert_eq(store.write_all(rows), 6)
  let earlier_snapshot = store.read_by_user("user:b")
  assert_eq(store.delete_all([]), 0)
  assert_eq(
    store.delete_all([f, a1, f, c, tuple("doc:missing", "reader", "user:b")]),
    3,
  )
  assert_eq(store.delete_all([f, a1, c]), 0)
  assert_eq(store.all_tuples().map(t => t.key()), [
    b.key(),
    a2.key(),
    binding.key(),
  ])
  assert_eq(store.all_objects("doc"), ["doc:a", "doc:b"])
  assert_eq(store.all_objects("folder"), [])
  assert_eq(store.all_users(), ["user:b", "group:x#member"])
  assert_eq(store.read_by_user("user:b").map(t => t.key()), [b.key(), a2.key()])
  assert_eq(store.read_userset("doc:a", "reader").map(t => t.key()), [
    binding.key(),
  ])
  assert_eq(store.read("doc:c", "writer").length(), 0)
  assert_eq(earlier_snapshot.length(), 3)
  assert_eq(store.write_all([a1, c, f, c]), 3)
  assert_eq(store.all_objects("doc"), ["doc:a", "doc:b", "doc:c"])
  assert_eq(store.delete_all(rows), 6)
  assert_eq(store.length(), 0)
  assert_eq(store.all_objects("doc"), [])
  assert_eq(store.write_all(rows), 6)
}

///|
test "batch delete agrees with individual writes and deletes over repeated rounds" {
  let batch = @store.MemoryStore::new()
  let single = @store.MemoryStore::new()
  let pool = Array::makei(73, fn(i) {
    tuple(
      "doc:" + (i % 11).to_string(),
      "r" + (i % 3).to_string(),
      "user:" + (i % 7).to_string(),
    )
  })
  for step in 0..<29 {
    let adds = Array::makei(33, fn(i) {
      pool[(5 * i + step * 3) % pool.length()]
    })
    assert_eq(batch.write_all(adds), single.write_all(adds))
    let drops = Array::makei(23, fn(i) {
      pool[(4 * (i % 17) + step * 7) % pool.length()]
    })
    let mut expected = 0
    for t in drops {
      if single.delete(t) {
        expected += 1
      }
    }
    assert_eq(batch.delete_all(drops), expected)
    assert_eq(
      batch.all_tuples().map(t => t.key()),
      single.all_tuples().map(t => t.key()),
    )
    assert_eq(batch.all_objects("doc"), single.all_objects("doc"))
    assert_eq(batch.all_users(), single.all_users())
    for i in 0..<11 {
      for j in 0..<3 {
        let obj = "doc:" + i.to_string()
        let rel = "r" + j.to_string()
        assert_eq(
          batch.read(obj, rel).map(t => t.key()),
          single.read(obj, rel).map(t => t.key()),
        )
      }
    }
    for i in 0..<7 {
      let u = "user:" + i.to_string()
      assert_eq(
        batch.read_by_user(u).map(t => t.key()),
        single.read_by_user(u).map(t => t.key()),
      )
    }
  }
}

///|
test "single delete stable compaction leaves earlier snapshots untouched" {
  let store = @store.MemoryStore::new()
  let first = tuple("doc:a", "viewer", "user:x")
  let middle = tuple("doc:a", "viewer", "user:y")
  let last = tuple("doc:a", "viewer", "user:z")
  let extra = tuple("doc:b", "viewer", "user:y")
  ignore(store.write_all([first, middle, last, extra]))
  let snapshot = store.read("doc:a", "viewer")
  let users = store.read_by_user("user:y")
  assert_true(store.delete(middle))
  assert_eq(store.read("doc:a", "viewer").map(t => t.user), ["user:x", "user:z"])
  assert_eq(store.read_by_user("user:y").map(t => t.object), ["doc:b"])
  assert_eq(snapshot.map(t => t.user), ["user:x", "user:y", "user:z"])
  assert_eq(users.map(t => t.object), ["doc:a", "doc:b"])
  assert_true(store.write(middle))
  assert_eq(store.read("doc:a", "viewer").map(t => t.user), [
    "user:x", "user:z", "user:y",
  ])
}

///|
test "userset reads return an isolated ordered projection" {
  let store = @store.MemoryStore::new()
  let first = tuple("doc:a", "viewer", "group:first#member")
  let second = tuple("doc:a", "viewer", "group:second#member")
  let wildcard = tuple("doc:a", "viewer", "user:*")
  let user = tuple("doc:a", "viewer", "user:anne")
  ignore(store.write_all([first, wildcard, user, second]))
  let usersets = store.read_userset("doc:a", "viewer")
  assert_eq(usersets.map(t => t.user), [first.user, second.user])
  usersets.clear()
  assert_eq(store.read_userset("doc:a", "viewer").map(t => t.user), [
    first.user,
    second.user,
  ])
  assert_eq(store.read("doc:a", "viewer").length(), 4)
  assert_eq(store.read_userset("doc:missing", "viewer").length(), 0)
}
