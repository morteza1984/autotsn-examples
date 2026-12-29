/-! Machine-checked proof of an AutoTSN schedule. Check it with Lean 4 (tested with 4.37):

    lean <this file>

Lean then prints, for each theorem at the end, "'…' depends on axioms: […]". If there is no error and no list
has `sorryAx`, Lean has proven them: the network is well formed, the schedule satisfies rules R1–R10 and its gate
lists G1–G6 of the AutoTSN schedule specification, and in every cycle every frame meets its queue bound, latency
limit and period, the window rules hold, and (with queue isolation) no frame shares an egress queue with another
stream. A schedule that breaks a rule ends with "… evaluated that the proposition Valid net is false", and
`sorryAx` appears in the lists. The file has five parts: the specification, the proofs that one cycle covers all
cycles, that queue isolation and the window rules hold in every cycle, and the network, its windows and gate lists
from the certificate. -/

/-!
# AutoTSN schedule specification in Lean (prototype)

Rules R1–R10 and G1–G6 of the AutoTSN schedule specification (draft of 2026-12-15) for one schedule and its gate
lists, written as executable definitions. `Valid net` is the statement "this network is well formed, this schedule
satisfies R1–R10 and its gate lists satisfy G1–G6"; a
generated file per certificate (`Certificates/*.lean`) contains the network and the windows and proves
`Valid net`, so Lean checks every rule instance itself. All times are natural or integer numbers of nanoseconds;
there is no rounding inside the rules.

The network is given as tables: devices (clock margin, bridge delay), cables (the two devices, line rate,
propagation delay), and streams with their route as a list of devices. Everything a rule needs per hop is derived
from these tables here, so the input cannot give one cable two rates or one device two margins (review finding L2).

What is trusted: this file (it must say what the specification says), Lean's kernel, and, for proofs by
`native_decide`, Lean's compiler. Not trusted: the studio, the schedulers, the certificate's own obligations, the
generator that writes the tables.
-/

namespace AutoTSN

/-! ## Inputs -/

structure Device where
  /-- clock margin `δ(v)` in ns -/
  margin : Nat
  /-- bridge delay `p(v)` in ns -/
  bridge : Nat
  deriving Repr

/-- A cable between devices `a` and `b` (indices into `devices`); it gives the link directions `(a,b)` and `(b,a)`. -/
structure Link where
  a : Nat
  b : Nat
  /-- line rate `r` in Mbit/s -/
  rate : Nat
  /-- propagation delay `c` in ns -/
  cable : Nat
  deriving Repr

/-- A stream; it is identified by its position in `Net.streams`. -/
structure Stream where
  /-- frame size `b` in bytes -/
  size : Nat
  /-- period `T`, latency limit `L` and jitter limit `J`, in ns -/
  period : Nat
  latency : Nat
  jitter : Nat
  /-- must be sent and delivered within its period (`withinPeriod`) -/
  within : Bool
  /-- the route `π = (v₀, …, vₘ)` from talker to listener, as device indices -/
  route : List Nat
  /-- optional per-stream time-aware priority; `none` uses `scheduledPcp` -/
  pcp : Option Nat := none
  deriving Repr

/-- A self-healing drain window on link direction `(src, dst)` during `[start, stop)`. -/
structure Drain where
  src : Nat
  dst : Nat
  start : Nat
  stop : Nat
  deriving Repr

/-- Largest best-effort frame on the wire: 1522 bytes plus preamble and inter-frame gap. -/
def maxBestEffortBytes : Nat := 1542

/-- A window: stream number `stream` may send one frame on the link direction `(src, dst)` during `[start, stop)`. -/
structure Window where
  stream : Nat
  src : Nat
  dst : Nat
  start : Nat
  stop : Nat
  deriving Repr

/-- An entry of a gate list as a device runs it: during `[start, stop)` the gates of the priorities whose bits are
set in `mask` are open (bit `p` = priority `p`). -/
structure Entry where
  start : Nat
  stop : Nat
  mask : Nat
  deriving Repr

/-- The gate list of the egress port of the link direction `(src, dst)`, and the PTP time at which it starts its
first cycle. -/
structure Port where
  src : Nat
  dst : Nat
  base : Nat
  entries : List Entry
  deriving Repr

structure Net where
  /-- cycle `H` in ns -/
  cycle : Nat
  /-- frame overhead `o` in bytes -/
  overhead : Nat
  /-- check queue isolation (R10) -/
  isolation : Bool
  devices : List Device
  links : List Link
  streams : List Stream
  windows : List Window
  /-- the time-aware priorities as a bit mask (bit `p` = priority `p`); scheduled streams use the highest of them (or `Stream.pcp`) -/
  tas : Nat
  ports : List Port
  /-- largest non-preemptable best-effort frame on the wire in bytes (1542 standard, 9042 jumbo, 147 for 802.1Qbu) -/
  guardBytes : Nat := maxBestEffortBytes
  /-- optional verified self-healing drain windows -/
  drains : List Drain := []
  deriving Repr

/-! ## Helpers -/

def insertSorted (x : Nat) : List Nat → List Nat
  | [] => [x]
  | y :: ys => if x ≤ y then x :: y :: ys else y :: insertSorted x ys

def isort : List Nat → List Nat
  | [] => []
  | x :: xs => insertSorted x (isort xs)

/-- `p x y` for every pair of elements at different positions of the list. -/
def allPairs {α : Type} (p : α → α → Bool) : List α → Bool
  | [] => true
  | x :: xs => xs.all (p x) && allPairs p xs

/-- Consecutive pairs of a list: the hops `(vₕ, vₕ₊₁)` of a route. -/
def consecutive : List Nat → List (Nat × Nat)
  | u :: v :: rest => (u, v) :: consecutive (v :: rest)
  | _ => []

/-- The elements with their positions. -/
def indexed {α : Type} (l : List α) : List (Nat × α) := (List.range l.length).zip l

def device (n : Net) (v : Nat) : Device := n.devices.getD v ⟨0, 0⟩

/-- The cable between `u` and `v`, in either direction. -/
def findLink (n : Net) (u v : Nat) : Option Link :=
  n.links.find? fun l => (l.a == u && l.b == v) || (l.a == v && l.b == u)

/-! ## Hops, derived from the tables -/

/-- One hop of a stream's route: the link direction `(src, dst)`, its cable, and the device `src` that sends it. -/
structure Hop where
  src : Nat
  dst : Nat
  rate : Nat
  cable : Nat
  /-- clock margin `δ(vₕ)` of the sending device -/
  margin : Nat
  /-- bridge delay `p(vₕ)` of the sending device (not used on hop 0) -/
  bridge : Nat
  deriving Repr

def hops (n : Net) (s : Stream) : List Hop :=
  (consecutive s.route).map fun (u, v) =>
    let l := (findLink n u v).getD ⟨u, v, 1, 0⟩
    { src := u, dst := v, rate := l.rate, cable := l.cable, margin := (device n u).margin, bridge := (device n u).bridge }

def talkerMargin (n : Net) (s : Stream) : Nat := (device n (s.route.headD 0)).margin
def listenerMargin (n : Net) (s : Stream) : Nat := (device n (s.route.getLastD 0)).margin
/-- Clock margin of the device that sends the last hop, `δ(vₘ₋₁)`. -/
def lastSenderMargin (n : Net) (s : Stream) : Nat := (((hops n s).getLast?).map (·.margin)).getD 0

/-- `τ`: transmission time of the stream's frame on a hop, `⌈8000 · (b + o) / r⌉` ns. -/
def tau (o : Nat) (s : Stream) (h : Hop) : Nat := (8000 * (s.size + o) + h.rate - 1) / h.rate

/-- Number of frames per cycle, `n(s) = H / T(s)`. -/
def frames (n : Net) (s : Stream) : Nat := n.cycle / s.period

/-! ## Well-formed networks (§2) -/

/-- A cable joins two different existing devices and has a positive line rate. -/
def wfLink (n : Net) (l : Link) : Bool :=
  l.a < n.devices.length && l.b < n.devices.length && l.a != l.b && l.rate > 0

/-- At most one cable between two devices: a link direction `(u,v)` is then one egress port. -/
def wfLinks (n : Net) : Bool :=
  n.links.all (wfLink n) &&
    allPairs (fun x y => !((x.a == y.a && x.b == y.b) || (x.a == y.b && x.b == y.a))) n.links

/-- A route has at least one hop (`m ≥ 1`, review finding L1), visits existing devices, none twice, and every
two consecutive devices are joined by a cable. -/
def wfRoute (n : Net) (s : Stream) : Bool :=
  s.route.length ≥ 2 && s.route.all (· < n.devices.length) && allPairs (· != ·) s.route &&
    (consecutive s.route).all fun (u, v) => (findLink n u v).isSome

def wellFormed (n : Net) : Bool :=
  n.cycle > 0 && wfLinks n && n.streams.all (wfRoute n) && n.windows.all (·.stream < n.streams.length)

/-! ## How a frame travels (specification §3) -/

/-- Opening times of stream `i`'s windows on the link direction `(src, dst)`, in increasing order. -/
def starts (n : Net) (i : Nat) (h : Hop) : List Nat :=
  isort ((n.windows.filter fun w => w.stream == i && w.src == h.src && w.dst == h.dst).map (·.start))

def firstAtLeast : List Nat → Nat → Nat → Option (Nat × Nat)
  | [], _, _ => none
  | a :: as, r, i => if r ≤ a then some (i, a) else firstAtLeast as r (i + 1)

/-- The earliest occurrence `a + q·H ≥ t` of one of the windows opening at `ws` (sorted): its index and time. -/
def nextOcc (H : Nat) (ws : List Nat) (t : Nat) : Nat × Nat :=
  let base := t / H * H
  match firstAtLeast ws (t - base) 0 with
  | some (j, a) => (j, base + a)
  | none => (0, base + H + ws.headD 0)

/-- What happens to a frame at a forwarding hop `h ≥ 1`: arrival of its last bit `Aₕ`, the time `tₕ` it is sent
on (the first window of its stream that opens once it is ready, `Aₕ + p(vₕ) + δ(vₕ₋₁) + δ(vₕ)`), the index of
that window, and the clock margin `δ(vₕ₋₁)` of the device that sent it. Margins bound each clock's offset from
the grandmaster, so the clocks of sender and forwarder differ by up to their sum. -/
structure Step where
  arrive : Nat
  send : Nat
  idx : Nat
  hop : Hop
  prev : Nat
  deriving Repr

/-- Follow a frame of stream `i` over the hops `h ≥ 1`, given the end `z` of its previous window, that hop's cable
and its sender's clock margin `m`. -/
def follow (n : Net) (i : Nat) (s : Stream) : List Hop → Nat → Nat → Nat → List Step
  | [], _, _, _ => []
  | hp :: rest, z, c, m =>
    let A := z + c
    let (j, t) := nextOcc n.cycle (starts n i hp) (A + hp.bridge + m + hp.margin)
    { arrive := A, send := t, idx := j, hop := hp, prev := m } ::
      follow n i s rest (t + tau n.overhead s hp) hp.cable hp.margin

/-- Frame `k` of the cycle: sent at `t₀`, its steps at the forwarding hops, and when its last bit reaches the
listener. -/
structure Trip where
  t0 : Nat
  steps : List Step
  arrival : Nat
  deriving Repr

def trip (n : Net) (i : Nat) (s : Stream) (k : Nat) : Trip :=
  match hops n s with
  | [] => { t0 := 0, steps := [], arrival := 0 }
  | h0 :: rest =>
    let t0 := (starts n i h0).getD k 0
    let steps := follow n i s rest (t0 + tau n.overhead s h0) h0.cable h0.margin
    let last := ((hops n s).getLast?).getD h0
    let z := match steps.getLast? with
      | some st => st.send + tau n.overhead s st.hop
      | none => t0 + tau n.overhead s h0
    { t0, steps, arrival := z + last.cable }

/-! ## Rules -/

/-- R1: the cycle is a multiple of the period. -/
def r1 (n : Net) (s : Stream) : Bool := s.period > 0 && n.cycle % s.period == 0

/-- R2 (per stream): one window per frame on every hop of the route. -/
def r2 (n : Net) (i : Nat) (s : Stream) : Bool :=
  (hops n s).all fun h =>
    (n.windows.filter fun w => w.stream == i && w.src == h.src && w.dst == h.dst).length == frames n s

/-- R2 (per window): every window lies on the route of its stream.
R3: it lies in the cycle and is exactly as long as the frame on that link. -/
def r2r3 (n : Net) (w : Window) : Bool :=
  let s := n.streams.getD w.stream ⟨0, 0, 0, 0, false, [], none⟩
  (hops n s).any fun h =>
    h.src == w.src && h.dst == w.dst && w.stop ≤ n.cycle && w.stop - w.start == tau n.overhead s h && w.start < w.stop

/-- R4: windows on the same link direction never overlap. -/
def r4 (n : Net) : Bool :=
  allPairs (fun a b => a.src != b.src || a.dst != b.dst || a.stop ≤ b.start || b.stop ≤ a.start) n.windows

/-- R5: on every forwarding hop, different frames of a cycle use different windows (hop 0: frame k is the k-th window). -/
def r5 (n : Net) (i : Nat) (s : Stream) : Bool :=
  let trips := (List.range (frames n s)).map (trip n i s)
  (List.range ((hops n s).length - 1)).all fun h =>
    allPairs (· != ·) (trips.map fun t => (t.steps.getD h ⟨0, 0, 0, ⟨0, 0, 1, 0, 0, 0⟩, 0⟩).idx)

/-- R6: a forwarded frame stays in its egress queue for less than its period: `tₕ + δ(vₕ) − (Aₕ − δ(vₕ₋₁)) < T`,
written without subtraction. -/
def r6 (s : Stream) (t : Trip) : Bool :=
  t.steps.all fun st => st.send + st.prev + st.hop.margin < s.period + st.arrive

/-- R7: latency from the talker's clock to the listener's, `arrival − t₀ + δ(vₘ₋₁) + δ(listener) ≤ L`. -/
def r7 (n : Net) (s : Stream) (t : Trip) : Bool :=
  t.arrival + lastSenderMargin n s + listenerMargin n s ≤ s.latency + t.t0

/-- R8: consecutive windows on the first and the last hop are `T ± J` apart, cyclically. -/
def r8 (n : Net) (i : Nat) (s : Stream) : Bool :=
  let T := s.period
  let J := s.jitter
  let ok (gap : Nat) : Bool := gap ≤ T + J && T ≤ gap + J
  let hopOk (h : Hop) : Bool :=
    let a := starts n i h
    let m := a.length
    m ≤ 1 || ((List.range (m - 1)).all fun k => ok (a.getD (k + 1) 0 - a.getD k 0)) && ok (a.getD 0 0 + n.cycle - a.getD (m - 1) 0)
  ((hops n s).head?.map hopOk).getD true && ((hops n s).getLast?.map hopOk).getD true

/-- R9: within-period streams: frame `k` is sent and delivered in period `k` of network time, clock margins of
talker and last sender included. -/
def r9 (n : Net) (s : Stream) (k : Nat) (t : Trip) : Bool :=
  !s.within || (k * s.period + talkerMargin n s ≤ t.t0 && t.arrival + lastSenderMargin n s ≤ (k + 1) * s.period)

/-! ### R10: queue isolation -/

/-- A queue stay `[a, b)` of a frame of stream number `stream` at the egress of the link direction `(src, dst)`. -/
structure Stay where
  src : Nat
  dst : Nat
  stream : Nat
  a : Int
  b : Int
  deriving Repr

/-- Two stays collide; a stay of length 0 (the talker's own frame) collides with a stay that is under way at
that instant or begins at it (open point O1, as the studio's check). -/
def conflict (a1 b1 a2 b2 : Int) : Bool :=
  if a1 == b1 && a2 == b2 then false
  else if a1 == b1 then decide (a2 ≤ a1 ∧ a1 < b2)
  else if a2 == b2 then decide (a1 ≤ a2 ∧ a2 < b1)
  else decide (a1 < b2 ∧ a2 < b1)

/-- Collision modulo the cycle. Stays start in `[0, H)` and are shorter than a period (R6), so shifting by `−H`,
`0` and `H` covers every case. -/
def conflictMod (H : Int) (x y : Stay) : Bool :=
  conflict x.a x.b (y.a - H) (y.b - H) || conflict x.a x.b y.a y.b || conflict x.a x.b (y.a + H) (y.b + H)

def norm (H : Int) (h : Hop) (stream : Nat) (a b : Int) : Stay :=
  let a' := Int.emod a H
  { src := h.src, dst := h.dst, stream, a := a', b := a' + (b - a) }

def stays (n : Net) (i : Nat) (s : Stream) : List Stay :=
  let H : Int := n.cycle
  match hops n s with
  | [] => []
  | h0 :: _ =>
    (List.range (frames n s)).flatMap fun k =>
      let t := trip n i s k
      norm H h0 i t.t0 t.t0 ::
        t.steps.map fun st => norm H st.hop i ((st.arrive : Int) - st.prev) ((st.send : Int) + st.hop.margin)

def r10 (n : Net) : Bool :=
  !n.isolation ||
    allPairs (fun x y => x.src != y.src || x.dst != y.dst || x.stream == y.stream || !conflictMod n.cycle x y)
      ((indexed n.streams).flatMap fun (i, s) => stays n i s)

/-! ## Gate lists (specification §8) -/

/-- `[a, b)` is covered by the intervals (sorted by start, may overlap). -/
def coverFrom (t b : Nat) : List (Nat × Nat) → Bool
  | [] => b ≤ t
  | (x, y) :: rest => if b ≤ t then true else if x ≤ t then coverFrom (max t y) b rest else false

def insertPair (p : Nat × Nat) : List (Nat × Nat) → List (Nat × Nat)
  | [] => [p]
  | q :: qs => if p.1 ≤ q.1 then p :: q :: qs else q :: insertPair p qs

def sortPairs : List (Nat × Nat) → List (Nat × Nat)
  | [] => []
  | p :: ps => insertPair p (sortPairs ps)

def covered (a b : Nat) (ivs : List (Nat × Nat)) : Bool := coverFrom a b (sortPairs ivs)

/-- Is the gate of priority `p` open in `mask`? -/
def isOpen (mask p : Nat) : Bool := (mask >>> p) % 2 == 1

/-- The priority of the scheduled streams: the highest time-aware one. -/
def scheduledPcp (n : Net) : Nat := ([7, 6, 5, 4, 3, 2, 1, 0].find? (isOpen n.tas ·)).getD 0

/-- The time-aware priority of stream `i`: its own assigned PCP, else `scheduledPcp`. -/
def streamPcp (n : Net) (i : Nat) : Nat :=
  match (n.streams.getD i ⟨0, 0, 0, 0, false, [], none⟩).pcp with
  | some p => p
  | none => scheduledPcp n

def opensTas (n : Net) (e : Entry) : Bool := e.mask &&& n.tas != 0
def opensBestEffort (n : Net) (e : Entry) : Bool := e.mask &&& (255 - n.tas % 256) != 0

/-- The guard band a port needs: transmission time of the largest non-preemptable best-effort frame (`n.guardBytes`) at its line rate. -/
def guardBand (n : Net) (p : Port) : Nat :=
  let r := ((findLink n p.src p.dst).map (·.rate)).getD 1
  (8000 * n.guardBytes + r - 1) / r

def windowsAt (n : Net) (p : Port) : List (Nat × Nat) :=
  (n.windows.filter fun w => w.src == p.src && w.dst == p.dst).map fun w => (w.start, w.stop)

def drainsAt (n : Net) (p : Port) : List (Nat × Nat) :=
  (n.drains.filter fun d => d.src == p.src && d.dst == p.dst).map fun d => (d.start, d.stop)

def tasWindowsAt (n : Net) (p : Port) : List (Nat × Nat) :=
  windowsAt n p ++ drainsAt n p

def portOf (n : Net) (src dst : Nat) : Option Port := n.ports.find? fun p => p.src == src && p.dst == dst

/-- Ports are egress ports of existing link directions, one gate list each. -/
def wfPorts (n : Net) : Bool :=
  n.ports.all (fun p => (findLink n p.src p.dst).isSome) && allPairs (fun p q => p.src != q.src || p.dst != q.dst) n.ports

/-- Every per-stream PCP override is one of the time-aware priorities in `n.tas`. -/
def wfStreamPcps (n : Net) : Bool :=
  n.streams.all fun s => match s.pcp with
    | none => true
    | some p => p < 8 && isOpen n.tas p

/-- Every self-healing drain window lies inside `[0, H)` on an existing port, is shorter than `H`,
and never overlaps any scheduled window on that port. -/
def wfDrains (n : Net) : Bool :=
  n.drains.all fun d =>
    (portOf n d.src d.dst).isSome && d.start < d.stop && d.stop ≤ n.cycle && d.stop - d.start < n.cycle &&
      (n.windows.filter fun w => w.src == d.src && w.dst == d.dst).all fun w =>
        d.stop ≤ w.start || w.stop ≤ d.start

/-- Fault-free invariance of self-healing drain windows: no scheduled frame's fault-free queue stay
ever overlaps any drain window modulo the cycle `H`. -/
def drainsSafe (n : Net) : Bool :=
  let allStays := (indexed n.streams).flatMap fun (i, s) => stays n i s
  n.drains.all fun d =>
    let ds : Stay := { src := d.src, dst := d.dst, stream := 0, a := (d.start : Int), b := (d.stop : Int) }
    allStays.all fun x => x.src != d.src || x.dst != d.dst || !conflictMod n.cycle x ds

/-- G1, G2: every gate list runs exactly one cycle `H`: its entries follow each other without gaps or overlaps
from 0 to `H`, each longer than 0. -/
def contiguous (H : Nat) : Nat → List Entry → Bool
  | t, [] => t == H
  | t, e :: es => e.start == t && e.start < e.stop && contiguous H e.stop es

def g12 (n : Net) : Bool := n.ports.all fun p => contiguous n.cycle 0 p.entries

/-- G3: every window lies in entries in which the gate of its stream's scheduled priority is open. -/
def g3 (n : Net) : Bool :=
  n.windows.all fun w =>
    match portOf n w.src w.dst with
    | none => false
    | some p => covered w.start w.stop ((p.entries.filter (isOpen ·.mask (streamPcp n w.stream))).map fun e => (e.start, e.stop))

/-- G4: outside the scheduled windows (and verified self-healing drain windows) of a port, its time-aware gates are closed. -/
def g4 (n : Net) : Bool :=
  n.ports.all fun p => (p.entries.filter (opensTas n)).all fun e => covered e.start e.stop (tasWindowsAt n p)

/-- G5: no best-effort gate is open during a window (or drain window), nor within the guard band the port's line rate
needs before it; across the end of the cycle too. No exception while another window runs: if that window's frame is
missing, a best-effort frame could start and run into the next window. -/
def g5 (n : Net) : Bool :=
  n.ports.all fun p =>
    let g := guardBand n p
    (tasWindowsAt n p).all fun (a, b) =>
      let zones := if g ≤ a then [(a - g, b)] else [(0, b), (n.cycle + a - g, n.cycle)]
      (p.entries.filter (opensBestEffort n)).all fun e =>
        zones.all fun (z1, z2) => z2 ≤ e.start || e.stop ≤ z1

/-- G6: all ports start their cycles together: their base times differ by whole cycles. -/
def g6 (n : Net) : Bool := allPairs (fun p q => p.base % n.cycle == q.base % n.cycle) n.ports

def gatesOk (n : Net) : Bool :=
  n.guardBytes > 0 && wfPorts n && wfStreamPcps n && wfDrains n && drainsSafe n && g12 n && g3 n && g4 n && g5 n && g6 n

/-! ## The statement -/

/-- Rules R1, R2, R5–R9 for stream number `i` (R5–R9 only once R1 and R2 hold, so frames are well defined). -/
def streamOk (n : Net) (i : Nat) (s : Stream) : Bool :=
  r1 n s && r2 n i s && r8 n i s && r5 n i s &&
    (List.range (frames n s)).all fun k =>
      let t := trip n i s k
      r6 s t && r7 n s t && r9 n s k t

def valid (n : Net) : Bool :=
  wellFormed n && (indexed n.streams).all (fun (i, s) => streamOk n i s) && n.windows.all (r2r3 n) && r4 n && r10 n &&
    gatesOk n

/-- The network is well formed, the schedule satisfies rules R1–R10 and its gate lists G1–G6 of the specification. -/
def Valid (n : Net) : Prop := valid n = true

instance (n : Net) : Decidable (Valid n) := inferInstanceAs (Decidable (valid n = true))

end AutoTSN


/-!
# One cycle covers all cycles (specification §5)

`Valid net` checks the rules over one cycle. Here, with ordinary proofs (no evaluation), that this is enough: the
windows repeat every cycle, so frame `k` of cycle `q` travels exactly like frame `k` of cycle 0, `q·H` later
(`tripAt_eq`). Hence every frame of every cycle meets the queue bound (R6), its latency limit (R7) and its own
period (R9, counted over all cycles), and uses the same windows (R5). These theorems hold for every network.
-/

namespace AutoTSN

theorem nextOcc_shift (H : Nat) (hH : 0 < H) (ws : List Nat) (t q : Nat) :
    nextOcc H ws (t + q * H) = ((nextOcc H ws t).1, (nextOcc H ws t).2 + q * H) := by
  have hdiv : (t + q * H) / H = t / H + q := Nat.add_mul_div_right t q hH
  have hbase : (t + q * H) / H * H = t / H * H + q * H := by rw [hdiv, Nat.add_mul]
  have hr : t + q * H - (t / H * H + q * H) = t - t / H * H := Nat.add_sub_add_right t (q * H) (t / H * H)
  unfold nextOcc
  simp only [hbase, hr]
  cases hf : firstAtLeast ws (t - t / H * H) 0 with
  | none => simp; omega
  | some p => obtain ⟨j, a⟩ := p; simp; omega

/-- A step `d` nanoseconds later. -/
def Step.shift (d : Nat) (st : Step) : Step := { st with arrive := st.arrive + d, send := st.send + d }

theorem follow_shift (n : Net) (hH : 0 < n.cycle) (i : Nat) (s : Stream) (q : Nat) :
    ∀ (hs : List Hop) (z c m : Nat),
      follow n i s hs (z + q * n.cycle) c m = (follow n i s hs z c m).map (Step.shift (q * n.cycle)) := by
  intro hs
  induction hs with
  | nil => intro z c m; simp [follow]
  | cons hp rest ih =>
    intro z c m
    have h1 : z + q * n.cycle + c + hp.bridge + m + hp.margin = (z + c + hp.bridge + m + hp.margin) + q * n.cycle := by
      omega
    simp only [follow, h1, nextOcc_shift _ hH]
    have h2 : ∀ x, x + q * n.cycle + tau n.overhead s hp = (x + tau n.overhead s hp) + q * n.cycle := by
      intro x; omega
    rw [h2, ih]
    simp [Step.shift, Nat.add_right_comm]

/-- Frame `k` of cycle `q`: the talker sends it in the `q`-th occurrence of its `k`-th window on hop 0, that is
`q·H` after frame `k` of cycle 0; from there it travels as `trip` describes. -/
def tripAt (n : Net) (i : Nat) (s : Stream) (q k : Nat) : Trip :=
  match hops n s with
  | [] => { t0 := q * n.cycle, steps := [], arrival := q * n.cycle }
  | h0 :: rest =>
    let t0 := (starts n i h0).getD k 0 + q * n.cycle
    let steps := follow n i s rest (t0 + tau n.overhead s h0) h0.cable h0.margin
    let last := ((hops n s).getLast?).getD h0
    let z := match steps.getLast? with
      | some st => st.send + tau n.overhead s st.hop
      | none => t0 + tau n.overhead s h0
    { t0, steps, arrival := z + last.cable }

/-- A trip `d` nanoseconds later. -/
def Trip.shift (d : Nat) (t : Trip) : Trip :=
  { t0 := t.t0 + d, steps := t.steps.map (Step.shift d), arrival := t.arrival + d }

/-- One cycle is enough (specification §5): frame `k` of every cycle `q` travels exactly like frame `k` of
cycle 0, `q·H` later. -/
theorem tripAt_eq (n : Net) (hH : 0 < n.cycle) (i : Nat) (s : Stream) (q k : Nat) :
    tripAt n i s q k = (trip n i s k).shift (q * n.cycle) := by
  unfold tripAt trip
  cases hh : hops n s with
  | nil => simp [Trip.shift]
  | cons h0 rest =>
    simp only []
    have h1 : (starts n i h0).getD k 0 + q * n.cycle + tau n.overhead s h0 =
        ((starts n i h0).getD k 0 + tau n.overhead s h0) + q * n.cycle := by omega
    rw [h1, follow_shift n hH, List.getLast?_map]
    cases (follow n i s rest ((starts n i h0).getD k 0 + tau n.overhead s h0) h0.cable h0.margin).getLast? with
    | none => simp [Trip.shift]; omega
    | some st => simp [Trip.shift, Step.shift]; omega

theorem r6_shift (s : Stream) (t : Trip) (d : Nat) : r6 s (t.shift d) = r6 s t := by
  unfold r6 Trip.shift
  simp only [List.all_map]
  congr 1
  funext st
  simp only [Function.comp, Step.shift]
  apply decide_eq_decide.mpr
  omega

theorem r7_shift (n : Net) (s : Stream) (t : Trip) (d : Nat) : r7 n s (t.shift d) = r7 n s t := by
  unfold r7 Trip.shift
  dsimp only
  apply decide_eq_decide.mpr
  omega

/-- R9 with the period counted over all cycles: frame `k` of cycle `q` belongs to period `q·n + k`. -/
def r9At (n : Net) (s : Stream) (p : Nat) (t : Trip) : Bool :=
  !s.within || (p * s.period + talkerMargin n s ≤ t.t0 && t.arrival + lastSenderMargin n s ≤ (p + 1) * s.period)

theorem r9_shift (n : Net) (s : Stream) (t : Trip) (q k : Nat) (hH : n.cycle = frames n s * s.period) :
    r9At n s (q * frames n s + k) (t.shift (q * n.cycle)) = r9 n s k t := by
  unfold r9At r9 Trip.shift
  dsimp only
  rw [hH]
  simp only [Nat.add_mul, Nat.mul_assoc, Nat.one_mul]
  cases s.within <;> simp
  congr 1 <;> apply decide_eq_decide.mpr <;> omega

/-- R5 in every cycle: frame `k` of cycle `q` uses, on every hop, the window with the same index as in cycle 0. -/
theorem windows_every_cycle (n : Net) (hH : 0 < n.cycle) (i : Nat) (s : Stream) (q k : Nat) :
    (tripAt n i s q k).steps.map (·.idx) = (trip n i s k).steps.map (·.idx) := by
  rw [tripAt_eq n hH]
  simp [Trip.shift, Step.shift, Function.comp_def]

/-- The statement of §5: if the network is valid (rules checked over one cycle), then in **every** cycle `q`, every
frame `k` of every stream leaves each egress queue before the next frame of its stream can arrive (R6), meets its
latency limit (R7) and, for within-period streams, is sent and delivered in its own period `q·n + k` (R9). -/
theorem every_cycle (n : Net) (h : Valid n) (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (q k : Nat) (hk : k < frames n s) :
    r6 s (tripAt n i s q k) = true ∧ r7 n s (tripAt n i s q k) = true ∧
      r9At n s (q * frames n s + k) (tripAt n i s q k) = true := by
  unfold Valid valid at h
  simp only [Bool.and_eq_true, List.all_eq_true] at h
  obtain ⟨⟨⟨⟨⟨hwf, hstreams⟩, -⟩, -⟩, -⟩, -⟩ := h
  have hH : 0 < n.cycle := by
    unfold wellFormed at hwf
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hwf
    exact hwf.1.1.1
  have hok := hstreams (i, s) hs
  unfold streamOk at hok
  simp only [Bool.and_eq_true, List.all_eq_true, List.mem_range] at hok
  obtain ⟨⟨⟨⟨hr1, -⟩, -⟩, -⟩, hframes⟩ := hok
  have hfr := hframes k hk
  have hcyc : n.cycle = frames n s * s.period := by
    unfold r1 at hr1
    simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hr1
    unfold frames
    exact (Nat.div_mul_cancel (Nat.dvd_of_mod_eq_zero hr1.2)).symm
  rw [tripAt_eq n hH, r6_shift, r7_shift, r9_shift n s _ q k hcyc]
  exact ⟨hfr.1.1, hfr.1.2, hfr.2⟩

end AutoTSN


/-!
# Queue isolation in every cycle (R10 over all cycles, specification §5)

`Valid net` compares the queue stays of one cycle, moved into `[0, H)`, with the shifts −H, 0 and H
(`conflictMod`). Here, with ordinary proofs: stays start in the first cycle and are shorter than a cycle (R6), so
no other shift can make them meet (`no_conflict_any_shift`); the stays of frame `k` in cycle `q` are those of
cycle 0, `q·H` later (`staysAt_shift`); hence frames of different streams never share an egress queue, in any
cycles (`isolation_every_cycle`). These theorems hold for every network.
-/

namespace AutoTSN

theorem conflict_shift (a1 b1 a2 b2 d : Int) :
    conflict (a1 + d) (b1 + d) (a2 + d) (b2 + d) = conflict a1 b1 a2 b2 := by
  unfold conflict
  by_cases h1 : a1 = b1 <;> by_cases h2 : a2 = b2 <;> simp [h1, h2] <;> omega

theorem conflict_comm (a1 b1 a2 b2 : Int) : conflict a1 b1 a2 b2 = conflict a2 b2 a1 b1 := by
  unfold conflict
  by_cases h1 : a1 = b1 <;> by_cases h2 : a2 = b2 <;> simp [h1, h2]
  exact Bool.and_comm _ _

/-- Two stays that start in the first cycle and are shorter than a cycle: if they do not collide when one is
shifted by −H, 0 or H (`conflictMod`), they do not collide for any shift by whole cycles. -/
theorem no_conflict_any_shift (H : Int) (hH : 0 < H) (x y : Stay)
    (hx0 : 0 ≤ x.a) (hxH : x.a < H) (hy0 : 0 ≤ y.a) (hyH : y.a < H)
    (hxl : x.b - x.a < H) (hyl : y.b - y.a < H)
    (hm : conflictMod H x y = false) (r : Int) :
    conflict x.a x.b (y.a + r * H) (y.b + r * H) = false := by
  unfold conflictMod at hm
  simp only [Bool.or_eq_false_iff] at hm
  obtain ⟨⟨hm1, hm0⟩, hp1⟩ := hm
  rcases (show r ≤ -2 ∨ r = -1 ∨ r = 0 ∨ r = 1 ∨ 2 ≤ r by omega) with hr | hr | hr | hr | hr
  · have hrH : r * H ≤ -2 * H := Int.mul_le_mul_of_nonneg_right hr (Int.le_of_lt hH)
    unfold conflict
    by_cases h1 : x.a = x.b <;> by_cases h2 : y.a + r * H = y.b + r * H <;> simp [h1, h2] <;> omega
  · subst hr
    have ea : y.a + -1 * H = y.a - H := by omega
    have eb : y.b + -1 * H = y.b - H := by omega
    rw [ea, eb]; exact hm1
  · subst hr; simpa using hm0
  · subst hr; simpa using hp1
  · have hrH : 2 * H ≤ r * H := Int.mul_le_mul_of_nonneg_right hr (Int.le_of_lt hH)
    unfold conflict
    by_cases h1 : x.a = x.b <;> by_cases h2 : y.a + r * H = y.b + r * H <;> simp [h1, h2] <;> omega

/-- The queue stays of one frame at their real times, not reduced to the first cycle: the talker's own frame at
the instant it is sent, a forwarded frame from `Aₕ − δ(vₕ₋₁)` until `tₕ + δ(vₕ)` (§4, R10). -/
def rawStays (n : Net) (i : Nat) (s : Stream) (t : Trip) : List Stay :=
  match hops n s with
  | [] => []
  | h0 :: _ =>
    { src := h0.src, dst := h0.dst, stream := i, a := t.t0, b := t.t0 } ::
      t.steps.map fun st =>
        { src := st.hop.src, dst := st.hop.dst, stream := i, a := (st.arrive : Int) - st.prev,
          b := (st.send : Int) + st.hop.margin }

/-- A stay moved into the first cycle, as `stays` compares them. -/
def normStay (H : Int) (x : Stay) : Stay := { x with a := Int.emod x.a H, b := Int.emod x.a H + (x.b - x.a) }

def shiftStay (d : Int) (x : Stay) : Stay := { x with a := x.a + d, b := x.b + d }

theorem stays_eq (n : Net) (i : Nat) (s : Stream) :
    stays n i s = (List.range (frames n s)).flatMap fun k => (rawStays n i s (trip n i s k)).map (normStay n.cycle) := by
  unfold stays rawStays norm normStay
  cases hops n s <;> simp [Function.comp_def]

theorem rawStays_shift (n : Net) (i : Nat) (s : Stream) (t : Trip) (d : Nat) :
    rawStays n i s (t.shift d) = (rawStays n i s t).map (shiftStay d) := by
  unfold rawStays Trip.shift shiftStay
  cases hops n s with
  | nil => simp
  | cons h0 rest =>
    simp only [List.map_cons, List.map_map, Function.comp_def, Step.shift, Int.natCast_add]
    congr 1
    apply List.map_congr_left
    intro x _
    simp only [Stay.mk.injEq, true_and]
    constructor <;> omega

theorem normStay_shift (H q : Int) (x : Stay) : normStay H (shiftStay (q * H) x) = normStay H x := by
  have h : Int.emod (x.a + q * H) H = Int.emod x.a H := Int.add_mul_emod_self_right x.a q H
  unfold normStay shiftStay
  simp only [h, Stay.mk.injEq, true_and]
  omega

theorem normStay_bounds (H : Int) (hH : 0 < H) (x : Stay) :
    0 ≤ (normStay H x).a ∧ (normStay H x).a < H ∧ (normStay H x).b - (normStay H x).a = x.b - x.a := by
  unfold normStay
  refine ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ hH, ?_⟩
  show Int.emod x.a H + (x.b - x.a) - Int.emod x.a H = x.b - x.a
  omega

/-- A collision of two stays at their real times is a collision of the stays moved into the first cycle, one of
them shifted by whole cycles. -/
theorem conflict_via_norm (H : Int) (x y : Stay) :
    conflict x.a x.b y.a y.b =
      conflict (normStay H x).a (normStay H x).b ((normStay H y).a + (y.a / H - x.a / H) * H)
        ((normStay H y).b + (y.a / H - x.a / H) * H) := by
  have hx : Int.emod x.a H + H * (x.a / H) = x.a := Int.emod_add_mul_ediv x.a H
  have hy : Int.emod y.a H + H * (y.a / H) = y.a := Int.emod_add_mul_ediv y.a H
  rw [← conflict_shift (normStay H x).a (normStay H x).b ((normStay H y).a + (y.a / H - x.a / H) * H)
    ((normStay H y).b + (y.a / H - x.a / H) * H) (x.a / H * H)]
  unfold normStay
  simp only [Int.sub_mul]
  rw [Int.mul_comm H (x.a / H)] at hx
  rw [Int.mul_comm H (y.a / H)] at hy
  congr 1 <;> omega

theorem allPairs_pairwise {α : Type} (p : α → α → Bool) (l : List α) (h : allPairs p l = true) :
    l.Pairwise (fun a b => p a b = true) := by
  induction l with
  | nil => exact List.Pairwise.nil
  | cons x xs ih =>
    simp only [allPairs, Bool.and_eq_true, List.all_eq_true] at h
    exact List.Pairwise.cons h.1 (ih h.2)

theorem pairwise_either {α : Type} {R : α → α → Prop} {l : List α} (h : l.Pairwise R) {x y : α}
    (hx : x ∈ l) (hy : y ∈ l) (hne : x ≠ y) : R x y ∨ R y x := by
  induction h with
  | nil => simp at hx
  | @cons a l ha _ ih =>
    simp only [List.mem_cons] at hx hy
    rcases hx with rfl | hx <;> rcases hy with rfl | hy
    · exact absurd rfl hne
    · exact Or.inl (ha _ hy)
    · exact Or.inr (ha _ hx)
    · exact ih hx hy

theorem rawStays_fields (n : Net) (i : Nat) (s : Stream) (t : Trip) (z : Stay) (hz : z ∈ rawStays n i s t)
    (h6 : r6 s t = true) (hT : 0 < s.period) : z.stream = i ∧ z.b - z.a < s.period := by
  unfold rawStays at hz
  unfold r6 at h6
  simp only [List.all_eq_true, decide_eq_true_eq] at h6
  cases hh : hops n s with
  | nil => simp [hh] at hz
  | cons h0 rest =>
    simp only [hh, List.mem_cons, List.mem_map] at hz
    rcases hz with rfl | ⟨st, hst, rfl⟩
    · simp; omega
    · have := h6 st hst
      refine ⟨rfl, ?_⟩
      show (st.send : Int) + st.hop.margin - ((st.arrive : Int) - st.prev) < s.period
      omega

/-- The queue stays of frame `k` of stream `i` in cycle `q`, at their real times. -/
def staysAt (n : Net) (i : Nat) (s : Stream) (q k : Nat) : List Stay := rawStays n i s (tripAt n i s q k)

theorem staysAt_shift (n : Net) (hH : 0 < n.cycle) (i : Nat) (s : Stream) (q k : Nat) (z : Stay)
    (hz : z ∈ staysAt n i s q k) :
    ∃ z0 ∈ rawStays n i s (trip n i s k), z = shiftStay ((q : Int) * n.cycle) z0 := by
  unfold staysAt at hz
  rw [tripAt_eq n hH, rawStays_shift, List.mem_map] at hz
  obtain ⟨z0, hz0, rfl⟩ := hz
  exact ⟨z0, hz0, by simp [Int.natCast_mul]⟩

/-- Two stays shorter than a cycle that do not collide in the first cycle (`conflictMod` of their normalised
forms) do not collide at their real times either. -/
theorem no_conflict_of_norm (H : Int) (hH : 0 < H) (x y : Stay) (hxl : x.b - x.a < H) (hyl : y.b - y.a < H)
    (hm : conflictMod H (normStay H x) (normStay H y) = false) : conflict x.a x.b y.a y.b = false := by
  rw [conflict_via_norm H x y]
  obtain ⟨hx0, hxH, hxe⟩ := normStay_bounds H hH x
  obtain ⟨hy0, hyH, hye⟩ := normStay_bounds H hH y
  exact no_conflict_any_shift H hH _ _ hx0 hxH hy0 hyH (by omega) (by omega) hm _

/-- R10 in every cycle: for a valid network with queue isolation on, the queue stays of frame `k` of stream `i` in
cycle `q` and of frame `k'` of another stream `i'` in cycle `q'` at the same egress port never collide. -/
theorem isolation_every_cycle (n : Net) (h : Valid n) (hiso : n.isolation = true)
    (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (i' : Nat) (s' : Stream) (hs' : (i', s') ∈ indexed n.streams) (hne : i ≠ i')
    (q k q' k' : Nat) (hk : k < frames n s) (hk' : k' < frames n s')
    (x : Stay) (hx : x ∈ staysAt n i s q k) (y : Stay) (hy : y ∈ staysAt n i' s' q' k')
    (hsrc : x.src = y.src) (hdst : x.dst = y.dst) :
    conflict x.a x.b y.a y.b = false := by
  unfold Valid valid at h
  simp only [Bool.and_eq_true, List.all_eq_true] at h
  obtain ⟨⟨⟨⟨⟨hwf, hstreams⟩, -⟩, -⟩, hr10⟩, -⟩ := h
  have hH : 0 < n.cycle := by
    unfold wellFormed at hwf
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hwf
    exact hwf.1.1.1
  have facts : ∀ j t, (j, t) ∈ indexed n.streams → ∀ m, m < frames n t →
      0 < t.period ∧ t.period ≤ n.cycle ∧ r6 t (trip n j t m) = true := by
    intro j t ht m hm
    have hok := hstreams (j, t) ht
    unfold streamOk at hok
    simp only [Bool.and_eq_true, List.all_eq_true, List.mem_range] at hok
    obtain ⟨⟨⟨⟨hr1, -⟩, -⟩, -⟩, hfr⟩ := hok
    unfold r1 at hr1
    simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hr1
    exact ⟨hr1.1, Nat.le_of_dvd hH (Nat.dvd_of_mod_eq_zero hr1.2), (hfr m hm).1.1⟩
  obtain ⟨hT, hTH, h6⟩ := facts i s hs k hk
  obtain ⟨hT', hTH', h6'⟩ := facts i' s' hs' k' hk'
  obtain ⟨x0, hx0, rfl⟩ := staysAt_shift n hH i s q k x hx
  obtain ⟨y0, hy0, rfl⟩ := staysAt_shift n hH i' s' q' k' y hy
  obtain ⟨hxs, hxl⟩ := rawStays_fields n i s _ x0 hx0 h6 hT
  obtain ⟨hys, hyl⟩ := rawStays_fields n i' s' _ y0 hy0 h6' hT'
  simp only [shiftStay] at hsrc hdst ⊢
  have memL : ∀ j t m z, (j, t) ∈ indexed n.streams → m < frames n t → z ∈ rawStays n j t (trip n j t m) →
      normStay n.cycle z ∈ (indexed n.streams).flatMap (fun (j, t) => stays n j t) := by
    intro j t m z ht hm hz
    rw [List.mem_flatMap]
    refine ⟨(j, t), ht, ?_⟩
    show normStay n.cycle z ∈ stays n j t
    rw [stays_eq, List.mem_flatMap]
    exact ⟨m, List.mem_range.mpr hm, List.mem_map.mpr ⟨z, hz, rfl⟩⟩
  unfold r10 at hr10
  simp only [hiso, Bool.not_true, Bool.false_or] at hr10
  have hP := allPairs_pairwise _ _ hr10
  have hne' : normStay n.cycle x0 ≠ normStay n.cycle y0 := by
    intro he
    apply hne
    have := congrArg Stay.stream he
    simp only [normStay] at this
    rw [← hxs, ← hys, this]
  have hxl' : x0.b - x0.a < (n.cycle : Int) := by omega
  have hyl' : y0.b - y0.a < (n.cycle : Int) := by omega
  -- the stays at their real times, as shifts of the cycle-0 stays
  have key : ∀ (u v : Stay) (du dv : Int), u.b - u.a < (n.cycle : Int) → v.b - v.a < (n.cycle : Int) →
      conflictMod n.cycle (normStay n.cycle u) (normStay n.cycle v) = false →
      conflict (u.a + du * n.cycle) (u.b + du * n.cycle) (v.a + dv * n.cycle) (v.b + dv * n.cycle) = false := by
    intro u v du dv hu hv hm
    have e := no_conflict_of_norm n.cycle (by omega) (shiftStay (du * n.cycle) u) (shiftStay (dv * n.cycle) v)
      (by simp only [shiftStay]; omega) (by simp only [shiftStay]; omega)
      (by rw [normStay_shift, normStay_shift]; exact hm)
    simpa only [shiftStay] using e
  rcases pairwise_either hP (memL i s k x0 hs hk hx0) (memL i' s' k' y0 hs' hk' hy0) hne' with hp | hp
  · simp only [normStay, Bool.or_eq_true, bne_iff_ne, ne_eq, beq_iff_eq, Bool.not_eq_eq_eq_not, Bool.not_true] at hp
    apply key x0 y0 _ _ hxl' hyl'
    rcases hp with ((h1 | h1) | h1) | h1
    · exact absurd hsrc h1
    · exact absurd hdst h1
    · exact absurd (by rw [← hxs, ← hys]; exact h1) hne
    · exact h1
  · simp only [normStay, Bool.or_eq_true, bne_iff_ne, ne_eq, beq_iff_eq, Bool.not_eq_eq_eq_not, Bool.not_true] at hp
    rw [conflict_comm]
    apply key y0 x0 _ _ hyl' hxl'
    rcases hp with ((h1 | h1) | h1) | h1
    · exact absurd hsrc.symm h1
    · exact absurd hdst.symm h1
    · exact absurd (by rw [← hxs, ← hys]; exact h1.symm) hne
    · exact h1

end AutoTSN


/-!
# The window rules in every cycle (R2–R4, R8 over all cycles, specification §5)

`Valid net` checks the windows of one cycle; every window then occurs once in every cycle, `q·H` later. Here, with
ordinary proofs, what that gives over all cycles: each window's occurrence in cycle `q` lies inside that cycle and
is as long as its frame (R3, `r3_every_cycle`), every cycle holds one occurrence per frame on every hop (R2,
`r2_every_cycle`), no two occurrences on one link direction overlap, also across cycles (R4, `r4_every_cycle`), and
on the first and the last hop consecutive openings over the whole time line, including from the last window of a
cycle to the first of the next, are `T ± J` apart (R8, `r8_all_openings`). For that, `isort` is shown to sort and to
keep every element (`isort_sorted`, `isort_perm`). These theorems hold for every network.
-/

namespace AutoTSN

/-! ## Sorting (`isort`) -/

theorem insertSorted_perm (x : Nat) (l : List Nat) : (insertSorted x l).Perm (x :: l) := by
  induction l with
  | nil => exact List.Perm.refl _
  | cons y ys ih =>
    unfold insertSorted
    split
    · exact List.Perm.refl _
    · exact (List.Perm.cons y ih).trans (List.Perm.swap x y ys)

theorem isort_perm (l : List Nat) : (isort l).Perm l := by
  induction l with
  | nil => exact List.Perm.refl _
  | cons x xs ih => exact (insertSorted_perm x _).trans (List.Perm.cons x ih)

theorem insertSorted_sorted (x : Nat) (l : List Nat) (h : l.Pairwise (· ≤ ·)) :
    (insertSorted x l).Pairwise (· ≤ ·) := by
  induction l with
  | nil => exact List.pairwise_singleton _ _
  | cons y ys ih =>
    unfold insertSorted
    have hy := List.pairwise_cons.mp h
    split
    · next hxy =>
      refine List.Pairwise.cons ?_ h
      intro z hz
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hxy
      · exact Nat.le_trans hxy (hy.1 z hz)
    · next hxy =>
      refine List.Pairwise.cons ?_ (ih hy.2)
      intro z hz
      rcases List.mem_cons.mp ((insertSorted_perm x ys).mem_iff.mp hz) with rfl | hz
      · omega
      · exact hy.1 z hz

theorem isort_sorted (l : List Nat) : (isort l).Pairwise (· ≤ ·) := by
  induction l with
  | nil => exact List.Pairwise.nil
  | cons x xs ih => exact insertSorted_sorted x _ ih

/-! ## What `Valid` says about windows -/

/-- The stream a window belongs to (as `r2r3` looks it up). -/
def streamOf (n : Net) (w : Window) : Stream := n.streams.getD w.stream ⟨0, 0, 0, 0, false, [], none⟩

theorem valid_parts (n : Net) (h : Valid n) :
    0 < n.cycle ∧ (∀ w ∈ n.windows, r2r3 n w = true) ∧ r4 n = true ∧
      ∀ i s, (i, s) ∈ indexed n.streams → r1 n s = true ∧ r2 n i s = true ∧ r8 n i s = true := by
  unfold Valid valid at h
  simp only [Bool.and_eq_true, List.all_eq_true] at h
  obtain ⟨⟨⟨⟨⟨hwf, hstreams⟩, h23⟩, h4⟩, -⟩, -⟩ := h
  refine ⟨?_, h23, h4, ?_⟩
  · unfold wellFormed at hwf
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hwf
    exact hwf.1.1.1
  · intro i s hs
    have hok := hstreams (i, s) hs
    unfold streamOk at hok
    simp only [Bool.and_eq_true] at hok
    exact ⟨hok.1.1.1.1, hok.1.1.1.2, hok.1.1.2⟩

theorem window_fields (n : Net) (w : Window) (h : r2r3 n w = true) :
    ∃ hp ∈ hops n (streamOf n w), hp.src = w.src ∧ hp.dst = w.dst ∧ w.start < w.stop ∧ w.stop ≤ n.cycle ∧
      w.stop - w.start = tau n.overhead (streamOf n w) hp := by
  unfold r2r3 at h
  simp only [List.any_eq_true, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at h
  obtain ⟨hp, hmem, ⟨⟨⟨⟨hs, hd⟩, hle⟩, htau⟩, hlt⟩⟩ := h
  exact ⟨hp, hmem, hs, hd, hlt, hle, htau⟩

/-- `x` lies in cycle `q` (`[q·H, (q+1)·H)`) exactly when `x / H = q`. -/
theorem in_cycle_iff (H x q : Nat) (hH : 0 < H) : (q * H ≤ x ∧ x < (q + 1) * H) ↔ x / H = q := by
  constructor
  · rintro ⟨h1, h2⟩
    have a : q ≤ x / H := (Nat.le_div_iff_mul_le hH).mpr h1
    have b : x / H < q + 1 := (Nat.div_lt_iff_lt_mul hH).mpr h2
    omega
  · intro h
    subst h
    exact ⟨Nat.div_mul_le_self x H, by rw [Nat.mul_comm]; exact Nat.lt_mul_div_succ x hH⟩

/-- An occurrence `a + q'·H` of a window opening at `a < H` lies in cycle `q` exactly when `q' = q`. -/
theorem occ_in_cycle (H a q q' : Nat) (hH : 0 < H) (ha : a < H) :
    (q * H ≤ a + q' * H ∧ a + q' * H < (q + 1) * H) ↔ q' = q := by
  rw [in_cycle_iff _ _ _ hH, Nat.add_mul_div_right _ _ hH, Nat.div_eq_of_lt ha, Nat.zero_add]

/-! ## R2, R3, R4 in every cycle -/

/-- R2 and R3 in every cycle: every window lies on a hop of its stream's route, and each of its occurrences
`[start + q·H, stop + q·H)` lies inside cycle `q` and is exactly as long as the frame on that hop. -/
theorem r3_every_cycle (n : Net) (h : Valid n) (w : Window) (hw : w ∈ n.windows) (q : Nat) :
    ∃ hp ∈ hops n (streamOf n w), hp.src = w.src ∧ hp.dst = w.dst ∧
      q * n.cycle ≤ w.start + q * n.cycle ∧ w.start + q * n.cycle < w.stop + q * n.cycle ∧
      w.stop + q * n.cycle ≤ (q + 1) * n.cycle ∧
      (w.stop + q * n.cycle) - (w.start + q * n.cycle) = tau n.overhead (streamOf n w) hp := by
  obtain ⟨-, h23, -, -⟩ := valid_parts n h
  obtain ⟨hp, hmem, hs, hd, hlt, hle, htau⟩ := window_fields n w (h23 w hw)
  refine ⟨hp, hmem, hs, hd, Nat.le_add_left _ _, by omega, ?_, by rw [Nat.add_sub_add_right]; exact htau⟩
  rw [Nat.succ_mul]
  omega

/-- R2 in every cycle: on every hop of its route, stream `i` has as many windows as frames per cycle, and each of
them occurs in cycle `q` exactly once (its occurrence `q'` lies in cycle `q` only for `q' = q`). -/
theorem r2_every_cycle (n : Net) (h : Valid n) (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (hp : Hop) (hhp : hp ∈ hops n s) (q : Nat) :
    (n.windows.filter fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst).length = frames n s ∧
      ∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q',
        (q * n.cycle ≤ w.start + q' * n.cycle ∧ w.start + q' * n.cycle < (q + 1) * n.cycle) ↔ q' = q := by
  obtain ⟨hH, h23, -, hst⟩ := valid_parts n h
  obtain ⟨-, h2, -⟩ := hst i s hs
  refine ⟨?_, ?_⟩
  · unfold r2 at h2
    simp only [List.all_eq_true, beq_iff_eq] at h2
    exact h2 hp hhp
  · intro w hw q'
    have hw' := (List.mem_filter.mp hw).1
    obtain ⟨-, -, -, -, hlt, hle, -⟩ := window_fields n w (h23 w hw')
    exact occ_in_cycle _ _ _ _ hH (by omega)

/-- R4 in every cycle: two different occurrences (another window, or the same window in another cycle) on the
same link direction never overlap. -/
theorem r4_every_cycle (n : Net) (h : Valid n) (j j' : Nat) (hj : j < n.windows.length)
    (hj' : j' < n.windows.length) (q q' : Nat) (hne : j ≠ j' ∨ q ≠ q')
    (hsrc : n.windows[j].src = n.windows[j'].src) (hdst : n.windows[j].dst = n.windows[j'].dst) :
    n.windows[j].stop + q * n.cycle ≤ n.windows[j'].start + q' * n.cycle ∨
      n.windows[j'].stop + q' * n.cycle ≤ n.windows[j].start + q * n.cycle := by
  obtain ⟨hH, h23, h4, -⟩ := valid_parts n h
  obtain ⟨-, -, -, -, hlt, hle, -⟩ := window_fields n _ (h23 _ (List.getElem_mem hj))
  obtain ⟨-, -, -, -, hlt', hle', -⟩ := window_fields n _ (h23 _ (List.getElem_mem hj'))
  rcases Nat.lt_trichotomy q q' with hq | rfl | hq
  · left
    have : (q + 1) * n.cycle ≤ q' * n.cycle := Nat.mul_le_mul_right _ hq
    rw [Nat.succ_mul] at this
    omega
  · have hjj : j ≠ j' := by
      rcases hne with h | h
      · exact h
      · exact absurd rfl h
    have hpw := List.pairwise_iff_getElem.mp (allPairs_pairwise _ _ h4)
    have key : ∀ x y : Window, x.src = y.src → x.dst = y.dst →
        (x.src != y.src || x.dst != y.dst || decide (x.stop ≤ y.start) || decide (y.stop ≤ x.start)) = true →
        x.stop ≤ y.start ∨ y.stop ≤ x.start := by
      intro x y hs hd hp
      simp [hs, hd] at hp
      exact hp
    rcases Nat.lt_or_gt_of_ne hjj with hjl | hjg
    · rcases key _ _ hsrc hdst (hpw j j' hj hj' hjl) with h | h <;> omega
    · rcases key _ _ hsrc.symm hdst.symm (hpw j' j hj' hj hjg) with h | h <;> omega
  · right
    have : (q' + 1) * n.cycle ≤ q * n.cycle := Nat.mul_le_mul_right _ hq
    rw [Nat.succ_mul] at this
    omega

/-! ## R8 in every cycle -/

/-- The `j`-th opening on the time line of windows that open at `a` (sorted) in every cycle: window `j mod m` of
cycle `j / m`, for `m` windows per cycle. -/
def occAt (H : Nat) (a : List Nat) (j : Nat) : Nat := a.getD (j % a.length) 0 + j / a.length * H

theorem getD_eq (a : List Nat) (k : Nat) (hk : k < a.length) : a.getD k 0 = a[k] :=
  (List.getElem_eq_getD 0).symm

theorem succ_divmod (m j : Nat) (hm : 0 < m) :
    (j % m + 1 < m ∧ (j + 1) % m = j % m + 1 ∧ (j + 1) / m = j / m) ∨
      (j % m + 1 = m ∧ (j + 1) % m = 0 ∧ (j + 1) / m = j / m + 1) := by
  have hj := Nat.div_add_mod j m
  have hk := Nat.mod_lt j hm
  have e : j + 1 = (j % m + 1) + m * (j / m) := by omega
  by_cases h1 : j % m + 1 < m
  · left
    refine ⟨h1, ?_, ?_⟩
    · rw [e, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt h1]
    · rw [e, Nat.add_mul_div_left _ _ hm, Nat.div_eq_of_lt h1, Nat.zero_add]
  · right
    have h2 : j % m + 1 = m := by omega
    have e' : j + 1 = m * (j / m + 1) := by rw [e, h2, Nat.mul_succ, Nat.add_comm]
    refine ⟨h2, ?_, ?_⟩
    · rw [e', Nat.mul_mod_right]
    · rw [e', Nat.mul_div_cancel_left _ hm]

theorem starts_mem (n : Net) (i : Nat) (hp : Hop) (x : Nat) :
    x ∈ starts n i hp ↔ ∃ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst),
      w.start = x := by
  unfold starts
  rw [(isort_perm _).mem_iff, List.mem_map]

theorem starts_length (n : Net) (i : Nat) (hp : Hop) :
    (starts n i hp).length = (n.windows.filter fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst).length := by
  unfold starts
  rw [(isort_perm _).length_eq, List.length_map]

/-- R8 in every cycle: on the first and the last hop, any two consecutive openings of stream `i`'s windows on the
time line (`occAt`, across the end of the cycle too) are in order and `T ± J` apart. -/
theorem r8_every_cycle (n : Net) (h : Valid n) (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (hp : Hop) (hfl : (hops n s).head? = some hp ∨ (hops n s).getLast? = some hp) (j : Nat) :
    occAt n.cycle (starts n i hp) j ≤ occAt n.cycle (starts n i hp) (j + 1) ∧
      occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j ≤ s.period + s.jitter ∧
      s.period ≤ occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j + s.jitter := by
  obtain ⟨hH, h23, -, hst⟩ := valid_parts n h
  obtain ⟨hr1, hr2, hr8⟩ := hst i s hs
  have hmem : hp ∈ hops n s := by
    rcases hfl with hf | hf
    · exact List.mem_of_head? hf
    · exact List.mem_of_getLast? hf
  have hop : (starts n i hp).length ≤ 1 ∨
      ((∀ k, k < (starts n i hp).length - 1 →
          (starts n i hp).getD (k + 1) 0 - (starts n i hp).getD k 0 ≤ s.period + s.jitter ∧
          s.period ≤ (starts n i hp).getD (k + 1) 0 - (starts n i hp).getD k 0 + s.jitter) ∧
        ((starts n i hp).getD 0 0 + n.cycle - (starts n i hp).getD ((starts n i hp).length - 1) 0 ≤ s.period + s.jitter ∧
          s.period ≤ (starts n i hp).getD 0 0 + n.cycle - (starts n i hp).getD ((starts n i hp).length - 1) 0 + s.jitter)) := by
    unfold r8 at hr8
    rcases hfl with hf | hf
    · rw [hf] at hr8
      simp only [Option.map_some, Option.getD_some, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
        List.all_eq_true, List.mem_range] at hr8
      exact hr8.1
    · rw [hf] at hr8
      simp only [Option.map_some, Option.getD_some, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
        List.all_eq_true, List.mem_range] at hr8
      exact hr8.2
  generalize ha : starts n i hp = a at hop
  have hm : a.length = frames n s := by
    rw [← ha, starts_length]
    unfold r2 at hr2
    simp only [List.all_eq_true, beq_iff_eq] at hr2
    exact hr2 hp hmem
  unfold r1 at hr1
  simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hr1
  obtain ⟨hT, hdiv⟩ := hr1
  have hcyc : n.cycle = frames n s * s.period := (Nat.div_mul_cancel (Nat.dvd_of_mod_eq_zero hdiv)).symm
  have hpos : 0 < a.length := by
    rw [hm]
    exact Nat.div_pos (Nat.le_of_dvd hH (Nat.dvd_of_mod_eq_zero hdiv)) hT
  -- every opening lies in the cycle, and the openings are sorted
  have hlt : ∀ k, k < a.length → a.getD k 0 < n.cycle := by
    intro k hk
    have hx : a.getD k 0 ∈ starts n i hp := by
      rw [ha, getD_eq _ _ hk]
      exact List.getElem_mem hk
    obtain ⟨w, hw, hwx⟩ := (starts_mem n i hp _).mp hx
    obtain ⟨-, -, -, -, h1, h2, -⟩ := window_fields n w (h23 w (List.mem_filter.mp hw).1)
    omega
  have hsorted : ∀ k, k + 1 < a.length → a.getD k 0 ≤ a.getD (k + 1) 0 := by
    intro k hk
    have hpw := List.pairwise_iff_getElem.mp (ha ▸ isort_sorted _ : a.Pairwise (· ≤ ·))
    rw [getD_eq _ _ (by omega), getD_eq _ _ hk]
    exact hpw k (k + 1) (by omega) hk (Nat.lt_succ_self k)
  unfold occAt
  rcases succ_divmod a.length j hpos with ⟨hk, hmod, hdv⟩ | ⟨hk, hmod, hdv⟩
  · -- the next opening in the same cycle
    rw [hmod, hdv, Nat.add_sub_add_right]
    have hs' := hsorted _ hk
    refine ⟨Nat.add_le_add_right hs' _, ?_⟩
    rcases hop with h1 | ⟨hin, -⟩
    · omega
    · exact hin _ (by omega)
  · -- the first opening of the next cycle
    rw [hmod, hdv, Nat.succ_mul]
    have hlast : j % a.length = a.length - 1 := by omega
    have hl := hlt _ (Nat.mod_lt j hpos)
    have e : a.getD 0 0 + (j / a.length * n.cycle + n.cycle) - (a.getD (j % a.length) 0 + j / a.length * n.cycle) =
        a.getD 0 0 + n.cycle - a.getD (j % a.length) 0 := by omega
    refine ⟨by omega, ?_⟩
    rw [e]
    rcases hop with h1 | ⟨-, hwrap⟩
    · -- one window per cycle: then the cycle is the period, and the openings are exactly `H` apart
      have h1' : a.length = 1 := by omega
      have hj0 : j % a.length = 0 := by omega
      have hHT : n.cycle = s.period := by rw [hcyc, ← hm, h1', Nat.one_mul]
      rw [hj0]
      omega
    · rw [hlast]
      exact hwrap

/-- Every opening of a window of stream `i` on the hop, in any cycle `q`, is one of the `occAt`. -/
theorem occAt_complete (n : Net) (i : Nat) (hp : Hop) (w : Window)
    (hw : w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst)) (q : Nat) :
    ∃ j, occAt n.cycle (starts n i hp) j = w.start + q * n.cycle := by
  obtain ⟨k, hk, hkx⟩ := List.mem_iff_getElem.mp ((starts_mem n i hp w.start).mpr ⟨w, hw, rfl⟩)
  have hpos : 0 < (starts n i hp).length := by omega
  refine ⟨k + q * (starts n i hp).length, ?_⟩
  unfold occAt
  rw [Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt hk, Nat.add_mul_div_right _ _ hpos, Nat.div_eq_of_lt hk,
    Nat.zero_add, getD_eq _ _ hk, hkx]

/-- R8 in every cycle, in full: on the first and the last hop, the openings of stream `i`'s windows over all
cycles are exactly the `occAt j`, in order; consecutive ones are `T ± J` apart, and no opening lies between them. -/
theorem r8_all_openings (n : Net) (h : Valid n) (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (hp : Hop) (hfl : (hops n s).head? = some hp ∨ (hops n s).getLast? = some hp) :
    (∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q,
        ∃ j, occAt n.cycle (starts n i hp) j = w.start + q * n.cycle) ∧
      (∀ j j', j ≤ j' → occAt n.cycle (starts n i hp) j ≤ occAt n.cycle (starts n i hp) j') ∧
      (∀ j, occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j ≤ s.period + s.jitter ∧
        s.period ≤ occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j + s.jitter) ∧
      (∀ j, ∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q,
        ¬ (occAt n.cycle (starts n i hp) j < w.start + q * n.cycle ∧
          w.start + q * n.cycle < occAt n.cycle (starts n i hp) (j + 1))) := by
  have step := r8_every_cycle n h i s hs hp hfl
  have mono : ∀ j j', j ≤ j' → occAt n.cycle (starts n i hp) j ≤ occAt n.cycle (starts n i hp) j' := by
    intro j j' hle
    induction hle with
    | refl => exact Nat.le_refl _
    | step _ ih => exact Nat.le_trans ih (step _).1
  refine ⟨fun w hw q => occAt_complete n i hp w hw q, mono, fun j => (step j).2, ?_⟩
  rintro j w hw q ⟨h1, h2⟩
  obtain ⟨j', hj'⟩ := occAt_complete n i hp w hw q
  rw [← hj'] at h1 h2
  rcases Nat.lt_or_ge j j' with hlt | hle
  · have := mono (j + 1) j' hlt
    omega
  · have := mono j' j hle
    omega

/-! ## All window rules together -/

/-- R2–R4 and R8 over all cycles: what `r2_every_cycle`, `r3_every_cycle`, `r4_every_cycle` and
`r8_all_openings` state, for one network. -/
def WindowRulesEveryCycle (n : Net) : Prop :=
  -- R2: per hop as many windows as frames, each occurring in cycle `q` exactly once
  (∀ i s, (i, s) ∈ indexed n.streams → ∀ hp ∈ hops n s, ∀ q,
    (n.windows.filter fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst).length = frames n s ∧
      ∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q',
        (q * n.cycle ≤ w.start + q' * n.cycle ∧ w.start + q' * n.cycle < (q + 1) * n.cycle) ↔ q' = q) ∧
  -- R2, R3: on the route, inside its cycle, as long as the frame
  (∀ w ∈ n.windows, ∀ q, ∃ hp ∈ hops n (streamOf n w), hp.src = w.src ∧ hp.dst = w.dst ∧
      q * n.cycle ≤ w.start + q * n.cycle ∧ w.start + q * n.cycle < w.stop + q * n.cycle ∧
      w.stop + q * n.cycle ≤ (q + 1) * n.cycle ∧
      (w.stop + q * n.cycle) - (w.start + q * n.cycle) = tau n.overhead (streamOf n w) hp) ∧
  -- R4: different occurrences on one link direction never overlap
  (∀ j j' (hj : j < n.windows.length) (hj' : j' < n.windows.length) q q', (j ≠ j' ∨ q ≠ q') →
    n.windows[j].src = n.windows[j'].src → n.windows[j].dst = n.windows[j'].dst →
    n.windows[j].stop + q * n.cycle ≤ n.windows[j'].start + q' * n.cycle ∨
      n.windows[j'].stop + q' * n.cycle ≤ n.windows[j].start + q * n.cycle) ∧
  -- R8: on the first and the last hop, consecutive openings over all cycles `T ± J` apart
  (∀ i s, (i, s) ∈ indexed n.streams → ∀ hp, ((hops n s).head? = some hp ∨ (hops n s).getLast? = some hp) →
    (∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q,
        ∃ j, occAt n.cycle (starts n i hp) j = w.start + q * n.cycle) ∧
      (∀ j j', j ≤ j' → occAt n.cycle (starts n i hp) j ≤ occAt n.cycle (starts n i hp) j') ∧
      (∀ j, occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j ≤ s.period + s.jitter ∧
        s.period ≤ occAt n.cycle (starts n i hp) (j + 1) - occAt n.cycle (starts n i hp) j + s.jitter) ∧
      (∀ j, ∀ w ∈ n.windows.filter (fun w => w.stream == i && w.src == hp.src && w.dst == hp.dst), ∀ q,
        ¬ (occAt n.cycle (starts n i hp) j < w.start + q * n.cycle ∧
          w.start + q * n.cycle < occAt n.cycle (starts n i hp) (j + 1))))

/-- For a valid network, the window rules R2–R4 and R8 hold over all cycles. -/
theorem window_rules_every_cycle (n : Net) (h : Valid n) : WindowRulesEveryCycle n :=
  ⟨fun i s hs hp hhp q => r2_every_cycle n h i s hs hp hhp q,
    fun w hw q => r3_every_cycle n h w hw q,
    fun j j' hj hj' q q' hne hs hd => r4_every_cycle n h j j' hj hj' q q' hne hs hd,
    fun i s hs hp hfl => r8_all_openings n h i s hs hp hfl⟩

end AutoTSN


/-!
# Freedom from interference under 802.1Qci (PSFP) and drain-window invariance over all cycles

Two theorems:
  1. `psfp_bounded_stay_no_interference`: in any valid network with queue isolation (`n.isolation = true`), if
     IEEE 802.1Qci per-stream filtering confines any conforming or faulty frame of stream `i` to a queue stay
     `[fa, fb)` contained inside one of stream `i`'s nominal stays (`SubStay fa fb x.a x.b`), then that frame
     cannot share an egress queue with any frame of any other stream `i' ≠ i` in any cycle `q'`.
  2. `drain_never_disturbs_fault_free`: in any valid network, no scheduled frame's fault-free queue stay in any
     cycle `q` ever overlaps any cycle occurrence `[d.start + qd·H, d.stop + qd·H)` of any verified self-healing
     drain window `d ∈ n.drains` on the same port.

Both theorems use ordinary proofs (standard Lean axioms only, no evaluation) and hold for every network.
-/

namespace AutoTSN

/-- `[fa, fb)` is a sub-stay of `[a, b)`: either both represent the same point or a point strictly inside `[a, b)`,
or a non-empty sub-interval `a ≤ fa < fb ≤ b`. -/
def SubStay (fa fb a b : Int) : Prop :=
  (fa = fb ∧ ((a = b ∧ fa = a) ∨ (a ≤ fa ∧ fa < b))) ∨ (a ≤ fa ∧ fa < fb ∧ fb ≤ b)

/-- Shrinking a stay to any sub-stay preserves non-conflict with every other stay. -/
theorem conflict_subinterval (fa fb a b ya yb : Int) (hsub : SubStay fa fb a b)
    (hno : conflict a b ya yb = false) :
    conflict fa fb ya yb = false := by
  unfold conflict at hno ⊢
  rcases hsub with ⟨rfl, ⟨rfl, rfl⟩ | ⟨h1, h2⟩⟩ | ⟨h1, h2, h3⟩
  · exact hno
  · by_cases hy : ya = yb <;> simp [show a ≠ b by omega, hy] at hno ⊢ <;> omega
  · by_cases hy : ya = yb <;> simp [show fa ≠ fb by omega, show a ≠ b by omega, hy] at hno ⊢ <;> omega

/-- Freedom from interference under IEEE 802.1Qci / PSFP:
in any valid network with queue isolation, any frame of stream `i` whose ingress-filtered queue stay `[fa, fb)`
lies inside its nominal stay `x ∈ staysAt n i s q k` cannot share an egress queue with any frame of any other
stream `i' ≠ i`, in any cycles `q` and `q'`. -/
theorem psfp_bounded_stay_no_interference (n : Net) (h : Valid n) (hiso : n.isolation = true)
    (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (i' : Nat) (s' : Stream) (hs' : (i', s') ∈ indexed n.streams) (hne : i ≠ i')
    (q k q' k' : Nat) (hk : k < frames n s) (hk' : k' < frames n s')
    (x : Stay) (hx : x ∈ staysAt n i s q k) (fa fb : Int) (hsub : SubStay fa fb x.a x.b)
    (y : Stay) (hy : y ∈ staysAt n i' s' q' k')
    (hsrc : x.src = y.src) (hdst : x.dst = y.dst) :
    conflict fa fb y.a y.b = false :=
  conflict_subinterval fa fb x.a x.b y.a y.b hsub
    (isolation_every_cycle n h hiso i s hs i' s' hs' hne q k q' k' hk hk' x hx y hy hsrc hdst)

/-- Fault-free invariance of self-healing drain windows over all cycles:
in any valid network, no scheduled frame's queue stay in any cycle `q` ever overlaps any cycle occurrence
`[d.start + qd·H, d.stop + qd·H)` of any verified drain window `d ∈ n.drains` on the same port. -/
theorem drain_never_disturbs_fault_free (n : Net) (h : Valid n)
    (d : Drain) (hd : d ∈ n.drains) (qd : Nat)
    (i : Nat) (s : Stream) (hs : (i, s) ∈ indexed n.streams)
    (q k : Nat) (hk : k < frames n s)
    (x : Stay) (hx : x ∈ staysAt n i s q k)
    (hsrc : x.src = d.src) (hdst : x.dst = d.dst) :
    conflict x.a x.b ((d.start : Int) + (qd : Int) * (n.cycle : Int))
      ((d.stop : Int) + (qd : Int) * (n.cycle : Int)) = false := by
  unfold Valid valid at h
  simp only [Bool.and_eq_true, List.all_eq_true] at h
  obtain ⟨⟨⟨⟨⟨hwf, hstreams⟩, -⟩, -⟩, -⟩, hgates⟩ := h
  have hH : 0 < n.cycle := by
    unfold wellFormed at hwf
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hwf
    exact hwf.1.1.1
  have hok := hstreams (i, s) hs
  unfold streamOk at hok
  simp only [Bool.and_eq_true, List.all_eq_true, List.mem_range] at hok
  obtain ⟨⟨⟨⟨hr1, -⟩, -⟩, -⟩, hfr⟩ := hok
  unfold r1 at hr1
  simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hr1
  have hT : 0 < s.period := hr1.1
  have hTH : s.period ≤ n.cycle := Nat.le_of_dvd hH (Nat.dvd_of_mod_eq_zero hr1.2)
  have h6 : r6 s (trip n i s k) = true := (hfr k hk).1.1
  unfold gatesOk at hgates
  simp only [Bool.and_eq_true] at hgates
  have hwfD : wfDrains n = true := hgates.1.1.1.1.1.1.2
  have hsafe : drainsSafe n = true := hgates.1.1.1.1.1.2
  unfold wfDrains at hwfD
  simp only [List.all_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hwfD
  have hd_wf := hwfD d hd
  have hd_lt : d.start < d.stop := hd_wf.1.1.1.2
  have hd_le : d.stop ≤ n.cycle := hd_wf.1.1.2
  have hd_len : d.stop - d.start < n.cycle := hd_wf.1.2
  obtain ⟨x0, hx0, rfl⟩ := staysAt_shift n hH i s q k x hx
  obtain ⟨-, hxl⟩ := rawStays_fields n i s _ x0 hx0 h6 hT
  simp only [shiftStay] at hsrc hdst ⊢
  have hmem : normStay n.cycle x0 ∈ (indexed n.streams).flatMap (fun (j, t) => stays n j t) := by
    rw [List.mem_flatMap]
    refine ⟨(i, s), hs, ?_⟩
    show normStay n.cycle x0 ∈ stays n i s
    rw [stays_eq, List.mem_flatMap]
    exact ⟨k, List.mem_range.mpr hk, List.mem_map.mpr ⟨x0, hx0, rfl⟩⟩
  unfold drainsSafe at hsafe
  simp only [List.all_eq_true, Bool.or_eq_true, bne_iff_ne, ne_eq, Bool.not_eq_eq_eq_not, Bool.not_true] at hsafe
  have hcm := hsafe d hd (normStay n.cycle x0) hmem
  have hconf : conflictMod n.cycle (normStay n.cycle x0)
      { src := d.src, dst := d.dst, stream := 0, a := (d.start : Int), b := (d.stop : Int) } = false := by
    rcases hcm with (h1 | h1) | h1
    · exact absurd hsrc h1
    · exact absurd hdst h1
    · exact h1
  let ds : Stay := { src := d.src, dst := d.dst, stream := 0, a := (d.start : Int), b := (d.stop : Int) }
  have hnorm_ds : normStay n.cycle ds = ds := by
    unfold normStay ds
    have hmod : Int.emod (d.start : Int) (n.cycle : Int) = (d.start : Int) :=
      Int.emod_eq_of_lt (by omega) (by omega)
    simp only [hmod, Stay.mk.injEq, true_and]
    omega
  have hres := no_conflict_of_norm n.cycle (by omega)
    (shiftStay ((q : Int) * (n.cycle : Int)) x0)
    (shiftStay ((qd : Int) * (n.cycle : Int)) ds)
    (by simp only [shiftStay]; omega)
    (by simp only [shiftStay, ds]; omega)
    (by rw [normStay_shift, normStay_shift, hnorm_ds]; exact hconf)
  simpa only [shiftStay, ds] using hres

end AutoTSN

open AutoTSN

/-! Generated from an AutoTSN schedule certificate (autotsn-certificate/1). Do not edit.
Network: Avionics with two networks
SHA-256 of the certificate inputs: 4f53661b9f9d7fd90a7c6b15164e2f90e61bccceec8b7e7bc1cf1a58fbb2b16d
Devices: 24, cables: 34, streams: 48, windows: 227. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- SW-A1
  ⟨1000, 1000⟩, -- SW-A2
  ⟨1000, 1000⟩, -- SW-B1
  ⟨1000, 1000⟩, -- SW-B2
  ⟨1000, 1000⟩, -- FCC-1
  ⟨1000, 1000⟩, -- FCC-2
  ⟨1000, 1000⟩, -- ADC-1
  ⟨1000, 1000⟩, -- ADC-2
  ⟨1000, 1000⟩, -- DU-1
  ⟨1000, 1000⟩, -- DU-2
  ⟨1000, 1000⟩, -- EEC-1
  ⟨1000, 1000⟩, -- EEC-2
  ⟨1000, 1000⟩, -- ACT-AL
  ⟨1000, 1000⟩, -- ACT-AR
  ⟨1000, 1000⟩, -- ACT-EL
  ⟨1000, 1000⟩, -- ACT-RU
  ⟨1000, 1000⟩, -- COM-1
  ⟨1000, 1000⟩, -- RDC-1
  ⟨1000, 1000⟩, -- RDC-3
  ⟨1000, 1000⟩, -- COM-2
  ⟨1000, 1000⟩, -- RDC-2
  ⟨1000, 1000⟩, -- SRV-1
  ⟨1000, 1000⟩, -- PL-1
  ⟨1000, 1000⟩ -- RDC-4
]

def links : List AutoTSN.Link := [
  ⟨0, 1, 1000, 175⟩,
  ⟨2, 3, 1000, 175⟩,
  ⟨4, 0, 1000, 40⟩,
  ⟨4, 2, 1000, 40⟩,
  ⟨5, 0, 1000, 40⟩,
  ⟨5, 2, 1000, 40⟩,
  ⟨6, 0, 100, 40⟩,
  ⟨6, 2, 100, 40⟩,
  ⟨7, 0, 100, 40⟩,
  ⟨7, 2, 100, 40⟩,
  ⟨8, 0, 1000, 40⟩,
  ⟨8, 2, 1000, 40⟩,
  ⟨9, 0, 1000, 40⟩,
  ⟨9, 2, 1000, 40⟩,
  ⟨10, 1, 100, 125⟩,
  ⟨10, 3, 100, 125⟩,
  ⟨11, 1, 100, 125⟩,
  ⟨11, 3, 100, 125⟩,
  ⟨12, 1, 100, 125⟩,
  ⟨12, 3, 100, 125⟩,
  ⟨13, 1, 100, 125⟩,
  ⟨13, 3, 100, 125⟩,
  ⟨14, 1, 100, 125⟩,
  ⟨14, 3, 100, 125⟩,
  ⟨15, 1, 100, 125⟩,
  ⟨15, 3, 100, 125⟩,
  ⟨16, 0, 1000, 50⟩,
  ⟨17, 0, 100, 50⟩,
  ⟨18, 1, 100, 50⟩,
  ⟨19, 2, 1000, 50⟩,
  ⟨20, 2, 100, 50⟩,
  ⟨21, 2, 1000, 50⟩,
  ⟨22, 3, 1000, 50⟩,
  ⟨23, 3, 100, 50⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [6, 0, 4] },
  -- S2
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [4, 0, 1, 12] },
  -- S3
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [12, 1, 0, 4] },
  -- S4
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [4, 0, 1, 13] },
  -- S5
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [13, 1, 0, 4] },
  -- S6
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [4, 0, 1, 14] },
  -- S7
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [14, 1, 0, 4] },
  -- S8
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [4, 0, 1, 15] },
  -- S9
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [15, 1, 0, 4] },
  -- S10
  { size := 128, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [4, 0, 1, 10] },
  -- S11
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [10, 1, 0, 4] },
  -- S12
  { size := 1000, period := 2000000, latency := 1000000, jitter := 50000, within := true, route := [4, 0, 8] },
  -- S13
  { size := 256, period := 2000000, latency := 500000, jitter := 50000, within := true, route := [6, 0, 8] },
  -- S14
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [10, 1, 0, 8] },
  -- S15
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [8, 0, 4] },
  -- S16
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [4, 0, 16] },
  -- S17
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [16, 0, 4] },
  -- S18
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [17, 0, 4] },
  -- S19
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [4, 0, 17] },
  -- S20
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [18, 1, 0, 4] },
  -- S21
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [4, 0, 1, 18] },
  -- S22
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [7, 2, 5] },
  -- S23
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [5, 2, 3, 12] },
  -- S24
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [12, 3, 2, 5] },
  -- S25
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [5, 2, 3, 13] },
  -- S26
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [13, 3, 2, 5] },
  -- S27
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [5, 2, 3, 14] },
  -- S28
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [14, 3, 2, 5] },
  -- S29
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [5, 2, 3, 15] },
  -- S30
  { size := 128, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [15, 3, 2, 5] },
  -- S31
  { size := 128, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [5, 2, 3, 11] },
  -- S32
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [11, 3, 2, 5] },
  -- S33
  { size := 1000, period := 2000000, latency := 1000000, jitter := 50000, within := true, route := [5, 2, 9] },
  -- S34
  { size := 256, period := 2000000, latency := 500000, jitter := 50000, within := true, route := [7, 2, 9] },
  -- S35
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [11, 3, 2, 9] },
  -- S36
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [9, 2, 5] },
  -- S37
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [5, 2, 19] },
  -- S38
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [19, 2, 5] },
  -- S39
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [20, 2, 5] },
  -- S40
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [5, 2, 20] },
  -- S41
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [23, 3, 2, 5] },
  -- S42
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [5, 2, 3, 23] },
  -- S43
  { size := 256, period := 500000, latency := 150000, jitter := 5000, within := true, route := [4, 0, 5] },
  -- S44
  { size := 256, period := 500000, latency := 150000, jitter := 5000, within := true, route := [5, 2, 4] },
  -- S45
  { size := 1500, period := 250000, latency := 250000, jitter := 20000, within := true, route := [22, 3, 2, 21] },
  -- S46
  { size := 1500, period := 1000000, latency := 1000000, jitter := 100000, within := true, route := [22, 3, 2, 19] },
  -- S47
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [21, 2, 3, 22] },
  -- S48
  { size := 1500, period := 1000000, latency := 1000000, jitter := 100000, within := true, route := [21, 2, 19] }
]

def windows0 : List AutoTSN.Window := [
  ⟨2, 12, 1, 1556, 13396⟩,
  ⟨2, 12, 1, 1001556, 1013396⟩,
  ⟨23, 12, 3, 67725, 79565⟩,
  ⟨23, 12, 3, 1067725, 1079565⟩,
  ⟨4, 13, 1, 6556, 18396⟩,
  ⟨4, 13, 1, 1006556, 1018396⟩,
  ⟨25, 13, 3, 317725, 329565⟩,
  ⟨25, 13, 3, 1317725, 1329565⟩,
  ⟨6, 14, 1, 11556, 23396⟩,
  ⟨6, 14, 1, 1011556, 1023396⟩,
  ⟨27, 14, 3, 23405, 35245⟩,
  ⟨27, 14, 3, 1023405, 1035245⟩,
  ⟨8, 15, 1, 16556, 28396⟩,
  ⟨8, 15, 1, 1016556, 1028396⟩,
  ⟨29, 15, 3, 28405, 40245⟩,
  ⟨29, 15, 3, 1028405, 1040245⟩,
  ⟨0, 6, 0, 1000, 12840⟩,
  ⟨12, 6, 0, 12840, 34920⟩,
  ⟨0, 6, 0, 1001000, 1012840⟩,
  ⟨21, 7, 2, 1000, 12840⟩,
  ⟨33, 7, 2, 12840, 34920⟩,
  ⟨21, 7, 2, 1001000, 1012840⟩,
  ⟨16, 16, 0, 2918, 7174⟩,
  ⟨37, 19, 2, 2918, 7174⟩,
  ⟨14, 8, 0, 1000, 2184⟩,
  ⟨35, 9, 2, 1000, 2184⟩,
  ⟨10, 10, 1, 11316, 33396⟩,
  ⟨13, 10, 1, 33396, 75956⟩,
  ⟨10, 10, 1, 1011316, 1033396⟩,
  ⟨31, 11, 3, 23165, 45245⟩,
  ⟨34, 11, 3, 45245, 87805⟩,
  ⟨31, 11, 3, 1023165, 1045245⟩,
  ⟨42, 4, 0, 1000, 3208⟩,
  ⟨1, 4, 0, 3208, 4392⟩,
  ⟨18, 4, 0, 4392, 6600⟩,
  ⟨5, 4, 0, 13208, 14392⟩,
  ⟨7, 4, 0, 18208, 19392⟩,
  ⟨9, 4, 0, 23208, 24392⟩,
  ⟨20, 4, 0, 29552, 31760⟩,
  ⟨11, 4, 0, 31760, 39920⟩,
  ⟨15, 4, 0, 39920, 44176⟩,
  ⟨42, 4, 0, 501000, 503208⟩,
  ⟨3, 4, 0, 503208, 504392⟩,
  ⟨42, 4, 0, 1001000, 1003208⟩,
  ⟨1, 4, 0, 1003208, 1004392⟩,
  ⟨5, 4, 0, 1013208, 1014392⟩,
  ⟨7, 4, 0, 1018208, 1019392⟩,
  ⟨9, 4, 0, 1023208, 1024392⟩,
  ⟨42, 4, 0, 1501000, 1503208⟩,
  ⟨3, 4, 0, 1503208, 1504392⟩,
  ⟨43, 5, 2, 1000, 3208⟩,
  ⟨22, 5, 2, 3208, 4392⟩,
  ⟨39, 5, 2, 4392, 6600⟩,
  ⟨26, 5, 2, 13208, 14392⟩,
  ⟨30, 5, 2, 23208, 24392⟩,
  ⟨28, 5, 2, 30576, 31760⟩,
  ⟨32, 5, 2, 31760, 39920⟩,
  ⟨36, 5, 2, 39920, 44176⟩,
  ⟨41, 5, 2, 44176, 46384⟩,
  ⟨43, 5, 2, 501000, 503208⟩,
  ⟨24, 5, 2, 503208, 504392⟩,
  ⟨43, 5, 2, 1001000, 1003208⟩,
  ⟨22, 5, 2, 1003208, 1004392⟩,
  ⟨26, 5, 2, 1013208, 1014392⟩,
  ⟨30, 5, 2, 1023208, 1024392⟩,
  ⟨28, 5, 2, 1030576, 1031760⟩,
  ⟨43, 5, 2, 1501000, 1503208⟩,
  ⟨24, 5, 2, 1503208, 1504392⟩,
  ⟨45, 22, 3, 43160, 55320⟩,
  ⟨44, 22, 3, 55320, 67480⟩,
  ⟨44, 22, 3, 305320, 317480⟩,
  ⟨44, 22, 3, 555320, 567480⟩,
  ⟨44, 22, 3, 805320, 817480⟩,
  ⟨45, 22, 3, 1043160, 1055320⟩,
  ⟨44, 22, 3, 1055320, 1067480⟩,
  ⟨44, 22, 3, 1305320, 1317480⟩,
  ⟨44, 22, 3, 1555320, 1567480⟩,
  ⟨44, 22, 3, 1805320, 1817480⟩,
  ⟨17, 17, 0, 1294, 43854⟩,
  ⟨38, 20, 2, 20191, 62751⟩,
  ⟨19, 18, 1, 1000, 43560⟩,
  ⟨40, 23, 3, 7760, 50320⟩,
  ⟨47, 21, 2, 46335, 58495⟩,
  ⟨46, 21, 2, 58495, 60703⟩,
  ⟨47, 21, 2, 1046335, 1058495⟩,
  ⟨15, 0, 16, 47216, 51472⟩,
  ⟨12, 0, 8, 37960, 40168⟩,
  ⟨11, 0, 8, 42960, 51120⟩,
  ⟨13, 0, 8, 86512, 90768⟩,
  ⟨14, 0, 4, 5224, 6408⟩,
  ⟨16, 0, 4, 10224, 14480⟩,
  ⟨0, 0, 4, 15880, 17064⟩,
  ⟨2, 0, 4, 20880, 22064⟩,
  ⟨4, 0, 4, 25880, 27064⟩,
  ⟨6, 0, 4, 30880, 32064⟩,
  ⟨8, 0, 4, 35880, 37064⟩,
  ⟨10, 0, 4, 41904, 44112⟩,
  ⟨17, 0, 4, 46904, 51160⟩,
  ⟨19, 0, 4, 54041, 58297⟩,
  ⟨0, 0, 4, 1015880, 1017064⟩,
  ⟨2, 0, 4, 1020880, 1022064⟩,
  ⟨4, 0, 4, 1025880, 1027064⟩,
  ⟨6, 0, 4, 1030880, 1032064⟩,
  ⟨8, 0, 4, 1035880, 1037064⟩,
  ⟨10, 0, 4, 1041904, 1044112⟩,
  ⟨42, 0, 5, 6248, 8456⟩,
  ⟨42, 0, 5, 506248, 508456⟩,
  ⟨42, 0, 5, 1006248, 1008456⟩,
  ⟨42, 0, 5, 1506248, 1508456⟩,
  ⟨18, 0, 17, 9640, 31720⟩,
  ⟨1, 0, 1, 7432, 8616⟩,
  ⟨5, 0, 1, 17432, 18616⟩,
  ⟨7, 0, 1, 22432, 23616⟩,
  ⟨9, 0, 1, 27432, 28616⟩,
  ⟨20, 0, 1, 34800, 37008⟩,
  ⟨3, 0, 1, 507432, 508616⟩,
  ⟨1, 0, 1, 1007432, 1008616⟩,
  ⟨5, 0, 1, 1017432, 1018616⟩,
  ⟨7, 0, 1, 1022432, 1023616⟩,
  ⟨9, 0, 1, 1027432, 1028616⟩,
  ⟨3, 0, 1, 1507432, 1508616⟩,
  ⟨1, 1, 12, 11791, 23631⟩,
  ⟨1, 1, 12, 1011791, 1023631⟩,
  ⟨3, 1, 13, 511791, 523631⟩,
  ⟨3, 1, 13, 1511791, 1523631⟩,
  ⟨5, 1, 14, 21791, 33631⟩,
  ⟨5, 1, 14, 1021791, 1033631⟩,
  ⟨7, 1, 15, 26791, 38631⟩,
  ⟨7, 1, 15, 1026791, 1038631⟩,
  ⟨9, 1, 10, 31791, 43631⟩,
  ⟨9, 1, 10, 1031791, 1043631⟩,
  ⟨20, 1, 18, 40183, 62263⟩,
  ⟨2, 1, 0, 16521, 17705⟩,
  ⟨4, 1, 0, 21521, 22705⟩,
  ⟨6, 1, 0, 26521, 27705⟩,
  ⟨8, 1, 0, 31521, 32705⟩,
  ⟨10, 1, 0, 36521, 38729⟩,
  ⟨19, 1, 0, 46610, 50866⟩,
  ⟨13, 1, 0, 79081, 83337⟩,
  ⟨2, 1, 0, 1016521, 1017705⟩,
  ⟨4, 1, 0, 1021521, 1022705⟩,
  ⟨6, 1, 0, 1026521, 1027705⟩,
  ⟨8, 1, 0, 1031521, 1032705⟩,
  ⟨10, 1, 0, 1036521, 1038729⟩,
  ⟨36, 2, 19, 47216, 51472⟩,
  ⟨47, 2, 19, 61545, 73705⟩,
  ⟨45, 2, 19, 73705, 85865⟩,
  ⟨47, 2, 19, 1061545, 1073705⟩,
  ⟨45, 2, 19, 1073705, 1085865⟩,
  ⟨33, 2, 9, 37960, 40168⟩,
  ⟨32, 2, 9, 42960, 51120⟩,
  ⟨34, 2, 9, 98361, 102617⟩,
  ⟨43, 2, 4, 6248, 8456⟩,
  ⟨43, 2, 4, 506248, 508456⟩,
  ⟨43, 2, 4, 1006248, 1008456⟩,
  ⟨43, 2, 4, 1506248, 1508456⟩,
  ⟨35, 2, 5, 5224, 6408⟩,
  ⟨37, 2, 5, 10224, 14480⟩,
  ⟨21, 2, 5, 15880, 17064⟩,
  ⟨27, 2, 5, 42729, 43913⟩,
  ⟨29, 2, 5, 47729, 48913⟩,
  ⟨31, 2, 5, 53753, 55961⟩,
  ⟨40, 2, 5, 60801, 65057⟩,
  ⟨38, 2, 5, 65801, 70057⟩,
  ⟨23, 2, 5, 87049, 88233⟩,
  ⟨25, 2, 5, 337049, 338233⟩,
  ⟨21, 2, 5, 1015880, 1017064⟩,
  ⟨27, 2, 5, 1042729, 1043913⟩,
  ⟨29, 2, 5, 1047729, 1048913⟩,
  ⟨31, 2, 5, 1053753, 1055961⟩,
  ⟨23, 2, 5, 1087049, 1088233⟩,
  ⟨25, 2, 5, 1337049, 1338233⟩,
  ⟨39, 2, 20, 9640, 31720⟩,
  ⟨44, 2, 21, 85865, 98025⟩,
  ⟨44, 2, 21, 335865, 348025⟩,
  ⟨44, 2, 21, 585865, 598025⟩,
  ⟨44, 2, 21, 835865, 848025⟩,
  ⟨44, 2, 21, 1085865, 1098025⟩,
  ⟨44, 2, 21, 1335865, 1348025⟩,
  ⟨44, 2, 21, 1585865, 1598025⟩,
  ⟨44, 2, 21, 1835865, 1848025⟩,
  ⟨22, 2, 3, 7432, 8616⟩,
  ⟨26, 2, 3, 17432, 18616⟩,
  ⟨30, 2, 3, 27432, 28616⟩,
  ⟨28, 2, 3, 34800, 35984⟩,
  ⟨41, 2, 3, 49424, 51632⟩,
  ⟨46, 2, 3, 63753, 65961⟩,
  ⟨24, 2, 3, 507432, 508616⟩,
  ⟨22, 2, 3, 1007432, 1008616⟩,
  ⟨26, 2, 3, 1017432, 1018616⟩,
  ⟨30, 2, 3, 1027432, 1028616⟩,
  ⟨28, 2, 3, 1034800, 1035984⟩,
  ⟨24, 2, 3, 1507432, 1508616⟩,
  ⟨22, 3, 12, 11791, 23631⟩,
  ⟨22, 3, 12, 1011791, 1023631⟩,
  ⟨24, 3, 13, 511791, 523631⟩,
  ⟨24, 3, 13, 1511791, 1523631⟩,
  ⟨26, 3, 14, 21791, 33631⟩,
  ⟨26, 3, 14, 1021791, 1033631⟩,
  ⟨28, 3, 15, 39159, 50999⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨28, 3, 15, 1039159, 1050999⟩,
  ⟨30, 3, 11, 31791, 43631⟩,
  ⟨30, 3, 11, 1031791, 1043631⟩,
  ⟨46, 3, 22, 69136, 71344⟩,
  ⟨41, 3, 23, 54807, 76887⟩,
  ⟨27, 3, 2, 38370, 39554⟩,
  ⟨29, 3, 2, 43370, 44554⟩,
  ⟨31, 3, 2, 48370, 50578⟩,
  ⟨40, 3, 2, 53370, 57626⟩,
  ⟨45, 3, 2, 58370, 70530⟩,
  ⟨44, 3, 2, 70530, 82690⟩,
  ⟨23, 3, 2, 82690, 83874⟩,
  ⟨34, 3, 2, 90930, 95186⟩,
  ⟨44, 3, 2, 320530, 332690⟩,
  ⟨25, 3, 2, 332690, 333874⟩,
  ⟨44, 3, 2, 570530, 582690⟩,
  ⟨44, 3, 2, 820530, 832690⟩,
  ⟨27, 3, 2, 1038370, 1039554⟩,
  ⟨29, 3, 2, 1043370, 1044554⟩,
  ⟨31, 3, 2, 1048370, 1050578⟩,
  ⟨45, 3, 2, 1058370, 1070530⟩,
  ⟨44, 3, 2, 1070530, 1082690⟩,
  ⟨23, 3, 2, 1082690, 1083874⟩,
  ⟨44, 3, 2, 1320530, 1332690⟩,
  ⟨25, 3, 2, 1332690, 1333874⟩,
  ⟨44, 3, 2, 1570530, 1582690⟩,
  ⟨44, 3, 2, 1820530, 1832690⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1

def ports0 : List AutoTSN.Port := [
  -- ACT-AL-p0
  { src := 12, dst := 1, base := 0, entries := [⟨0, 1556, 0⟩, ⟨1556, 13396, 128⟩, ⟨13396, 878196, 127⟩, ⟨878196, 1001556, 0⟩, ⟨1001556, 1013396, 128⟩, ⟨1013396, 1878196, 127⟩, ⟨1878196, 2000000, 0⟩] },
  -- ACT-AL-p1
  { src := 12, dst := 3, base := 0, entries := [⟨0, 67725, 0⟩, ⟨67725, 79565, 128⟩, ⟨79565, 944365, 127⟩, ⟨944365, 1067725, 0⟩, ⟨1067725, 1079565, 128⟩, ⟨1079565, 1944365, 127⟩, ⟨1944365, 2000000, 0⟩] },
  -- ACT-AR-p0
  { src := 13, dst := 1, base := 0, entries := [⟨0, 6556, 0⟩, ⟨6556, 18396, 128⟩, ⟨18396, 883196, 127⟩, ⟨883196, 1006556, 0⟩, ⟨1006556, 1018396, 128⟩, ⟨1018396, 1883196, 127⟩, ⟨1883196, 2000000, 0⟩] },
  -- ACT-AR-p1
  { src := 13, dst := 3, base := 0, entries := [⟨0, 194365, 127⟩, ⟨194365, 317725, 0⟩, ⟨317725, 329565, 128⟩, ⟨329565, 1194365, 127⟩, ⟨1194365, 1317725, 0⟩, ⟨1317725, 1329565, 128⟩, ⟨1329565, 2000000, 127⟩] },
  -- ACT-EL-p0
  { src := 14, dst := 1, base := 0, entries := [⟨0, 11556, 0⟩, ⟨11556, 23396, 128⟩, ⟨23396, 888196, 127⟩, ⟨888196, 1011556, 0⟩, ⟨1011556, 1023396, 128⟩, ⟨1023396, 1888196, 127⟩, ⟨1888196, 2000000, 0⟩] },
  -- ACT-EL-p1
  { src := 14, dst := 3, base := 0, entries := [⟨0, 23405, 0⟩, ⟨23405, 35245, 128⟩, ⟨35245, 900045, 127⟩, ⟨900045, 1023405, 0⟩, ⟨1023405, 1035245, 128⟩, ⟨1035245, 1900045, 127⟩, ⟨1900045, 2000000, 0⟩] },
  -- ACT-RU-p0
  { src := 15, dst := 1, base := 0, entries := [⟨0, 16556, 0⟩, ⟨16556, 28396, 128⟩, ⟨28396, 893196, 127⟩, ⟨893196, 1016556, 0⟩, ⟨1016556, 1028396, 128⟩, ⟨1028396, 1893196, 127⟩, ⟨1893196, 2000000, 0⟩] },
  -- ACT-RU-p1
  { src := 15, dst := 3, base := 0, entries := [⟨0, 28405, 0⟩, ⟨28405, 40245, 128⟩, ⟨40245, 905045, 127⟩, ⟨905045, 1028405, 0⟩, ⟨1028405, 1040245, 128⟩, ⟨1040245, 1905045, 127⟩, ⟨1905045, 2000000, 0⟩] },
  -- ADC-1-p0
  { src := 6, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 34920, 128⟩, ⟨34920, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- ADC-2-p1
  { src := 7, dst := 2, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 34920, 128⟩, ⟨34920, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- COM-1-p1
  { src := 16, dst := 0, base := 0, entries := [⟨0, 2918, 0⟩, ⟨2918, 7174, 128⟩, ⟨7174, 1990582, 127⟩, ⟨1990582, 2000000, 0⟩] },
  -- COM-2-p0
  { src := 19, dst := 2, base := 0, entries := [⟨0, 2918, 0⟩, ⟨2918, 7174, 128⟩, ⟨7174, 1990582, 127⟩, ⟨1990582, 2000000, 0⟩] },
  -- DU-1-p0
  { src := 8, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- DU-2-p1
  { src := 9, dst := 2, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- EEC-1-p0
  { src := 10, dst := 1, base := 0, entries := [⟨0, 11316, 0⟩, ⟨11316, 75956, 128⟩, ⟨75956, 887956, 127⟩, ⟨887956, 1011316, 0⟩, ⟨1011316, 1033396, 128⟩, ⟨1033396, 1887956, 127⟩, ⟨1887956, 2000000, 0⟩] },
  -- EEC-2-p1
  { src := 11, dst := 3, base := 0, entries := [⟨0, 23165, 0⟩, ⟨23165, 87805, 128⟩, ⟨87805, 899805, 127⟩, ⟨899805, 1023165, 0⟩, ⟨1023165, 1045245, 128⟩, ⟨1045245, 1899805, 127⟩, ⟨1899805, 2000000, 0⟩] },
  -- FCC-1-p0
  { src := 4, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 6600, 128⟩, ⟨6600, 13208, 0⟩, ⟨13208, 14392, 128⟩, ⟨14392, 18208, 0⟩, ⟨18208, 19392, 128⟩, ⟨19392, 23208, 0⟩, ⟨23208, 24392, 128⟩, ⟨24392, 29552, 0⟩, ⟨29552, 44176, 128⟩, ⟨44176, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 504392, 128⟩, ⟨504392, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1004392, 128⟩, ⟨1004392, 1013208, 0⟩, ⟨1013208, 1014392, 128⟩, ⟨1014392, 1018208, 0⟩, ⟨1018208, 1019392, 128⟩, ⟨1019392, 1023208, 0⟩, ⟨1023208, 1024392, 128⟩, ⟨1024392, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1504392, 128⟩, ⟨1504392, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- FCC-2-p2
  { src := 5, dst := 2, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 6600, 128⟩, ⟨6600, 13208, 0⟩, ⟨13208, 14392, 128⟩, ⟨14392, 23208, 0⟩, ⟨23208, 24392, 128⟩, ⟨24392, 30576, 0⟩, ⟨30576, 46384, 128⟩, ⟨46384, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 504392, 128⟩, ⟨504392, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1004392, 128⟩, ⟨1004392, 1013208, 0⟩, ⟨1013208, 1014392, 128⟩, ⟨1014392, 1023208, 0⟩, ⟨1023208, 1024392, 128⟩, ⟨1024392, 1030576, 0⟩, ⟨1030576, 1031760, 128⟩, ⟨1031760, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1504392, 128⟩, ⟨1504392, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- PL-1-p0
  { src := 22, dst := 3, base := 0, entries := [⟨0, 30824, 127⟩, ⟨30824, 43160, 0⟩, ⟨43160, 67480, 128⟩, ⟨67480, 292984, 127⟩, ⟨292984, 305320, 0⟩, ⟨305320, 317480, 128⟩, ⟨317480, 542984, 127⟩, ⟨542984, 555320, 0⟩, ⟨555320, 567480, 128⟩, ⟨567480, 792984, 127⟩, ⟨792984, 805320, 0⟩, ⟨805320, 817480, 128⟩, ⟨817480, 1030824, 127⟩, ⟨1030824, 1043160, 0⟩, ⟨1043160, 1067480, 128⟩, ⟨1067480, 1292984, 127⟩, ⟨1292984, 1305320, 0⟩, ⟨1305320, 1317480, 128⟩, ⟨1317480, 1542984, 127⟩, ⟨1542984, 1555320, 0⟩, ⟨1555320, 1567480, 128⟩, ⟨1567480, 1792984, 127⟩, ⟨1792984, 1805320, 0⟩, ⟨1805320, 1817480, 128⟩, ⟨1817480, 2000000, 127⟩] },
  -- RDC-1-p2
  { src := 17, dst := 0, base := 0, entries := [⟨0, 1294, 0⟩, ⟨1294, 43854, 128⟩, ⟨43854, 1877934, 127⟩, ⟨1877934, 2000000, 0⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- RDC-2-p0
  { src := 20, dst := 2, base := 0, entries := [⟨0, 20191, 0⟩, ⟨20191, 62751, 128⟩, ⟨62751, 1896831, 127⟩, ⟨1896831, 2000000, 0⟩] },
  -- RDC-3-p2
  { src := 18, dst := 1, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 43560, 128⟩, ⟨43560, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- RDC-4-p0
  { src := 23, dst := 3, base := 0, entries := [⟨0, 7760, 0⟩, ⟨7760, 50320, 128⟩, ⟨50320, 1884400, 127⟩, ⟨1884400, 2000000, 0⟩] },
  -- SRV-1-p0
  { src := 21, dst := 2, base := 0, entries := [⟨0, 33999, 127⟩, ⟨33999, 46335, 0⟩, ⟨46335, 60703, 128⟩, ⟨60703, 1033999, 127⟩, ⟨1033999, 1046335, 0⟩, ⟨1046335, 1058495, 128⟩, ⟨1058495, 2000000, 127⟩] },
  -- SW-A1-p0
  { src := 0, dst := 16, base := 0, entries := [⟨0, 34880, 127⟩, ⟨34880, 47216, 0⟩, ⟨47216, 51472, 128⟩, ⟨51472, 2000000, 127⟩] },
  -- SW-A1-p9
  { src := 0, dst := 8, base := 0, entries := [⟨0, 25624, 127⟩, ⟨25624, 37960, 0⟩, ⟨37960, 40168, 128⟩, ⟨40168, 42960, 0⟩, ⟨42960, 51120, 128⟩, ⟨51120, 74176, 127⟩, ⟨74176, 86512, 0⟩, ⟨86512, 90768, 128⟩, ⟨90768, 2000000, 127⟩] },
  -- SW-A1-p3
  { src := 0, dst := 4, base := 0, entries := [⟨0, 5224, 0⟩, ⟨5224, 6408, 128⟩, ⟨6408, 10224, 0⟩, ⟨10224, 14480, 128⟩, ⟨14480, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 20880, 0⟩, ⟨20880, 22064, 128⟩, ⟨22064, 25880, 0⟩, ⟨25880, 27064, 128⟩, ⟨27064, 30880, 0⟩, ⟨30880, 32064, 128⟩, ⟨32064, 35880, 0⟩, ⟨35880, 37064, 128⟩, ⟨37064, 41904, 0⟩, ⟨41904, 44112, 128⟩, ⟨44112, 46904, 0⟩, ⟨46904, 51160, 128⟩, ⟨51160, 54041, 0⟩, ⟨54041, 58297, 128⟩, ⟨58297, 1003544, 127⟩, ⟨1003544, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1020880, 0⟩, ⟨1020880, 1022064, 128⟩, ⟨1022064, 1025880, 0⟩, ⟨1025880, 1027064, 128⟩, ⟨1027064, 1030880, 0⟩, ⟨1030880, 1032064, 128⟩, ⟨1032064, 1035880, 0⟩, ⟨1035880, 1037064, 128⟩, ⟨1037064, 1041904, 0⟩, ⟨1041904, 1044112, 128⟩, ⟨1044112, 1992888, 127⟩, ⟨1992888, 2000000, 0⟩] },
  -- SW-A1-p7
  { src := 0, dst := 5, base := 0, entries := [⟨0, 6248, 0⟩, ⟨6248, 8456, 128⟩, ⟨8456, 493912, 127⟩, ⟨493912, 506248, 0⟩, ⟨506248, 508456, 128⟩, ⟨508456, 993912, 127⟩, ⟨993912, 1006248, 0⟩, ⟨1006248, 1008456, 128⟩, ⟨1008456, 1493912, 127⟩, ⟨1493912, 1506248, 0⟩, ⟨1506248, 1508456, 128⟩, ⟨1508456, 1993912, 127⟩, ⟨1993912, 2000000, 0⟩] },
  -- SW-A1-p4
  { src := 0, dst := 17, base := 0, entries := [⟨0, 9640, 0⟩, ⟨9640, 31720, 128⟩, ⟨31720, 1886280, 127⟩, ⟨1886280, 2000000, 0⟩] },
  -- SW-A1-p1
  { src := 0, dst := 1, base := 0, entries := [⟨0, 7432, 0⟩, ⟨7432, 8616, 128⟩, ⟨8616, 17432, 0⟩, ⟨17432, 18616, 128⟩, ⟨18616, 22432, 0⟩, ⟨22432, 23616, 128⟩, ⟨23616, 27432, 0⟩, ⟨27432, 28616, 128⟩, ⟨28616, 34800, 0⟩, ⟨34800, 37008, 128⟩, ⟨37008, 495096, 127⟩, ⟨495096, 507432, 0⟩, ⟨507432, 508616, 128⟩, ⟨508616, 995096, 127⟩, ⟨995096, 1007432, 0⟩, ⟨1007432, 1008616, 128⟩, ⟨1008616, 1017432, 0⟩, ⟨1017432, 1018616, 128⟩, ⟨1018616, 1022432, 0⟩, ⟨1022432, 1023616, 128⟩, ⟨1023616, 1027432, 0⟩, ⟨1027432, 1028616, 128⟩, ⟨1028616, 1495096, 127⟩, ⟨1495096, 1507432, 0⟩, ⟨1507432, 1508616, 128⟩, ⟨1508616, 1995096, 127⟩, ⟨1995096, 2000000, 0⟩] },
  -- SW-A2-p2
  { src := 1, dst := 12, base := 0, entries := [⟨0, 11791, 0⟩, ⟨11791, 23631, 128⟩, ⟨23631, 888431, 127⟩, ⟨888431, 1011791, 0⟩, ⟨1011791, 1023631, 128⟩, ⟨1023631, 1888431, 127⟩, ⟨1888431, 2000000, 0⟩] },
  -- SW-A2-p6
  { src := 1, dst := 13, base := 0, entries := [⟨0, 388431, 127⟩, ⟨388431, 511791, 0⟩, ⟨511791, 523631, 128⟩, ⟨523631, 1388431, 127⟩, ⟨1388431, 1511791, 0⟩, ⟨1511791, 1523631, 128⟩, ⟨1523631, 2000000, 127⟩] },
  -- SW-A2-p5
  { src := 1, dst := 14, base := 0, entries := [⟨0, 21791, 0⟩, ⟨21791, 33631, 128⟩, ⟨33631, 898431, 127⟩, ⟨898431, 1021791, 0⟩, ⟨1021791, 1033631, 128⟩, ⟨1033631, 1898431, 127⟩, ⟨1898431, 2000000, 0⟩] },
  -- SW-A2-p1
  { src := 1, dst := 15, base := 0, entries := [⟨0, 26791, 0⟩, ⟨26791, 38631, 128⟩, ⟨38631, 903431, 127⟩, ⟨903431, 1026791, 0⟩, ⟨1026791, 1038631, 128⟩, ⟨1038631, 1903431, 127⟩, ⟨1903431, 2000000, 0⟩] },
  -- SW-A2-p7
  { src := 1, dst := 10, base := 0, entries := [⟨0, 31791, 0⟩, ⟨31791, 43631, 128⟩, ⟨43631, 908431, 127⟩, ⟨908431, 1031791, 0⟩, ⟨1031791, 1043631, 128⟩, ⟨1043631, 1908431, 127⟩, ⟨1908431, 2000000, 0⟩] },
  -- SW-A2-p4
  { src := 1, dst := 18, base := 0, entries := [⟨0, 40183, 0⟩, ⟨40183, 62263, 128⟩, ⟨62263, 1916823, 127⟩, ⟨1916823, 2000000, 0⟩] },
  -- SW-A2-p3
  { src := 1, dst := 0, base := 0, entries := [⟨0, 4185, 127⟩, ⟨4185, 16521, 0⟩, ⟨16521, 17705, 128⟩, ⟨17705, 21521, 0⟩, ⟨21521, 22705, 128⟩, ⟨22705, 26521, 0⟩, ⟨26521, 27705, 128⟩, ⟨27705, 31521, 0⟩, ⟨31521, 32705, 128⟩, ⟨32705, 36521, 0⟩, ⟨36521, 38729, 128⟩, ⟨38729, 46610, 0⟩, ⟨46610, 50866, 128⟩, ⟨50866, 66745, 127⟩, ⟨66745, 79081, 0⟩, ⟨79081, 83337, 128⟩, ⟨83337, 1004185, 127⟩, ⟨1004185, 1016521, 0⟩, ⟨1016521, 1017705, 128⟩, ⟨1017705, 1021521, 0⟩, ⟨1021521, 1022705, 128⟩, ⟨1022705, 1026521, 0⟩, ⟨1026521, 1027705, 128⟩, ⟨1027705, 1031521, 0⟩, ⟨1031521, 1032705, 128⟩, ⟨1032705, 1036521, 0⟩, ⟨1036521, 1038729, 128⟩, ⟨1038729, 2000000, 127⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- SW-B1-p2
  { src := 2, dst := 19, base := 0, entries := [⟨0, 34880, 127⟩, ⟨34880, 47216, 0⟩, ⟨47216, 51472, 128⟩, ⟨51472, 61545, 0⟩, ⟨61545, 85865, 128⟩, ⟨85865, 1049209, 127⟩, ⟨1049209, 1061545, 0⟩, ⟨1061545, 1085865, 128⟩, ⟨1085865, 2000000, 127⟩] },
  -- SW-B1-p5
  { src := 2, dst := 9, base := 0, entries := [⟨0, 25624, 127⟩, ⟨25624, 37960, 0⟩, ⟨37960, 40168, 128⟩, ⟨40168, 42960, 0⟩, ⟨42960, 51120, 128⟩, ⟨51120, 86025, 127⟩, ⟨86025, 98361, 0⟩, ⟨98361, 102617, 128⟩, ⟨102617, 2000000, 127⟩] },
  -- SW-B1-p7
  { src := 2, dst := 4, base := 0, entries := [⟨0, 6248, 0⟩, ⟨6248, 8456, 128⟩, ⟨8456, 493912, 127⟩, ⟨493912, 506248, 0⟩, ⟨506248, 508456, 128⟩, ⟨508456, 993912, 127⟩, ⟨993912, 1006248, 0⟩, ⟨1006248, 1008456, 128⟩, ⟨1008456, 1493912, 127⟩, ⟨1493912, 1506248, 0⟩, ⟨1506248, 1508456, 128⟩, ⟨1508456, 1993912, 127⟩, ⟨1993912, 2000000, 0⟩] },
  -- SW-B1-p3
  { src := 2, dst := 5, base := 0, entries := [⟨0, 5224, 0⟩, ⟨5224, 6408, 128⟩, ⟨6408, 10224, 0⟩, ⟨10224, 14480, 128⟩, ⟨14480, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 30393, 127⟩, ⟨30393, 42729, 0⟩, ⟨42729, 43913, 128⟩, ⟨43913, 47729, 0⟩, ⟨47729, 48913, 128⟩, ⟨48913, 53753, 0⟩, ⟨53753, 55961, 128⟩, ⟨55961, 60801, 0⟩, ⟨60801, 65057, 128⟩, ⟨65057, 65801, 0⟩, ⟨65801, 70057, 128⟩, ⟨70057, 74713, 127⟩, ⟨74713, 87049, 0⟩, ⟨87049, 88233, 128⟩, ⟨88233, 324713, 127⟩, ⟨324713, 337049, 0⟩, ⟨337049, 338233, 128⟩, ⟨338233, 1003544, 127⟩, ⟨1003544, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1030393, 127⟩, ⟨1030393, 1042729, 0⟩, ⟨1042729, 1043913, 128⟩, ⟨1043913, 1047729, 0⟩, ⟨1047729, 1048913, 128⟩, ⟨1048913, 1053753, 0⟩, ⟨1053753, 1055961, 128⟩, ⟨1055961, 1074713, 127⟩, ⟨1074713, 1087049, 0⟩, ⟨1087049, 1088233, 128⟩, ⟨1088233, 1324713, 127⟩, ⟨1324713, 1337049, 0⟩, ⟨1337049, 1338233, 128⟩, ⟨1338233, 1992888, 127⟩, ⟨1992888, 2000000, 0⟩] },
  -- SW-B1-p6
  { src := 2, dst := 20, base := 0, entries := [⟨0, 9640, 0⟩, ⟨9640, 31720, 128⟩, ⟨31720, 1886280, 127⟩, ⟨1886280, 2000000, 0⟩] },
  -- SW-B1-p10
  { src := 2, dst := 21, base := 0, entries := [⟨0, 73529, 127⟩, ⟨73529, 85865, 0⟩, ⟨85865, 98025, 128⟩, ⟨98025, 323529, 127⟩, ⟨323529, 335865, 0⟩, ⟨335865, 348025, 128⟩, ⟨348025, 573529, 127⟩, ⟨573529, 585865, 0⟩, ⟨585865, 598025, 128⟩, ⟨598025, 823529, 127⟩, ⟨823529, 835865, 0⟩, ⟨835865, 848025, 128⟩, ⟨848025, 1073529, 127⟩, ⟨1073529, 1085865, 0⟩, ⟨1085865, 1098025, 128⟩, ⟨1098025, 1323529, 127⟩, ⟨1323529, 1335865, 0⟩, ⟨1335865, 1348025, 128⟩, ⟨1348025, 1573529, 127⟩, ⟨1573529, 1585865, 0⟩, ⟨1585865, 1598025, 128⟩, ⟨1598025, 1823529, 127⟩, ⟨1823529, 1835865, 0⟩, ⟨1835865, 1848025, 128⟩, ⟨1848025, 2000000, 127⟩] },
  -- SW-B1-p9
  { src := 2, dst := 3, base := 0, entries := [⟨0, 7432, 0⟩, ⟨7432, 8616, 128⟩, ⟨8616, 17432, 0⟩, ⟨17432, 18616, 128⟩, ⟨18616, 27432, 0⟩, ⟨27432, 28616, 128⟩, ⟨28616, 34800, 0⟩, ⟨34800, 35984, 128⟩, ⟨35984, 37088, 127⟩, ⟨37088, 49424, 0⟩, ⟨49424, 51632, 128⟩, ⟨51632, 63753, 0⟩, ⟨63753, 65961, 128⟩, ⟨65961, 495096, 127⟩, ⟨495096, 507432, 0⟩, ⟨507432, 508616, 128⟩, ⟨508616, 995096, 127⟩, ⟨995096, 1007432, 0⟩, ⟨1007432, 1008616, 128⟩, ⟨1008616, 1017432, 0⟩, ⟨1017432, 1018616, 128⟩, ⟨1018616, 1027432, 0⟩, ⟨1027432, 1028616, 128⟩, ⟨1028616, 1034800, 0⟩, ⟨1034800, 1035984, 128⟩, ⟨1035984, 1495096, 127⟩, ⟨1495096, 1507432, 0⟩, ⟨1507432, 1508616, 128⟩, ⟨1508616, 1995096, 127⟩, ⟨1995096, 2000000, 0⟩] },
  -- SW-B2-p0
  { src := 3, dst := 12, base := 0, entries := [⟨0, 11791, 0⟩, ⟨11791, 23631, 128⟩, ⟨23631, 888431, 127⟩, ⟨888431, 1011791, 0⟩, ⟨1011791, 1023631, 128⟩, ⟨1023631, 1888431, 127⟩, ⟨1888431, 2000000, 0⟩] },
  -- SW-B2-p4
  { src := 3, dst := 13, base := 0, entries := [⟨0, 388431, 127⟩, ⟨388431, 511791, 0⟩, ⟨511791, 523631, 128⟩, ⟨523631, 1388431, 127⟩, ⟨1388431, 1511791, 0⟩, ⟨1511791, 1523631, 128⟩, ⟨1523631, 2000000, 127⟩] },
  -- SW-B2-p1
  { src := 3, dst := 14, base := 0, entries := [⟨0, 21791, 0⟩, ⟨21791, 33631, 128⟩, ⟨33631, 898431, 127⟩, ⟨898431, 1021791, 0⟩, ⟨1021791, 1033631, 128⟩, ⟨1033631, 1898431, 127⟩, ⟨1898431, 2000000, 0⟩] },
  -- SW-B2-p5
  { src := 3, dst := 15, base := 0, entries := [⟨0, 39159, 0⟩, ⟨39159, 50999, 128⟩, ⟨50999, 915799, 127⟩, ⟨915799, 1039159, 0⟩, ⟨1039159, 1050999, 128⟩, ⟨1050999, 1915799, 127⟩, ⟨1915799, 2000000, 0⟩] },
  -- SW-B2-p3
  { src := 3, dst := 11, base := 0, entries := [⟨0, 31791, 0⟩, ⟨31791, 43631, 128⟩, ⟨43631, 908431, 127⟩, ⟨908431, 1031791, 0⟩, ⟨1031791, 1043631, 128⟩, ⟨1043631, 1908431, 127⟩, ⟨1908431, 2000000, 0⟩] },
  -- SW-B2-p2
  { src := 3, dst := 22, base := 0, entries := [⟨0, 56800, 127⟩, ⟨56800, 69136, 0⟩, ⟨69136, 71344, 128⟩, ⟨71344, 2000000, 127⟩] },
  -- SW-B2-p6
  { src := 3, dst := 23, base := 0, entries := [⟨0, 54807, 0⟩, ⟨54807, 76887, 128⟩, ⟨76887, 1931447, 127⟩, ⟨1931447, 2000000, 0⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- SW-B2-p11
  { src := 3, dst := 2, base := 0, entries := [⟨0, 26034, 127⟩, ⟨26034, 38370, 0⟩, ⟨38370, 39554, 128⟩, ⟨39554, 43370, 0⟩, ⟨43370, 44554, 128⟩, ⟨44554, 48370, 0⟩, ⟨48370, 50578, 128⟩, ⟨50578, 53370, 0⟩, ⟨53370, 57626, 128⟩, ⟨57626, 58370, 0⟩, ⟨58370, 83874, 128⟩, ⟨83874, 90930, 0⟩, ⟨90930, 95186, 128⟩, ⟨95186, 308194, 127⟩, ⟨308194, 320530, 0⟩, ⟨320530, 333874, 128⟩, ⟨333874, 558194, 127⟩, ⟨558194, 570530, 0⟩, ⟨570530, 582690, 128⟩, ⟨582690, 808194, 127⟩, ⟨808194, 820530, 0⟩, ⟨820530, 832690, 128⟩, ⟨832690, 1026034, 127⟩, ⟨1026034, 1038370, 0⟩, ⟨1038370, 1039554, 128⟩, ⟨1039554, 1043370, 0⟩, ⟨1043370, 1044554, 128⟩, ⟨1044554, 1048370, 0⟩, ⟨1048370, 1050578, 128⟩, ⟨1050578, 1058370, 0⟩, ⟨1058370, 1083874, 128⟩, ⟨1083874, 1308194, 127⟩, ⟨1308194, 1320530, 0⟩, ⟨1320530, 1333874, 128⟩, ⟨1333874, 1558194, 127⟩, ⟨1558194, 1570530, 0⟩, ⟨1570530, 1582690, 128⟩, ⟨1582690, 1808194, 127⟩, ⟨1808194, 1820530, 0⟩, ⟨1820530, 1832690, 128⟩, ⟨1832690, 2000000, 127⟩] }
]
def ports : List AutoTSN.Port := ports0 ++ ports1 ++ ports2 ++ ports3

def net : AutoTSN.Net := { cycle := 2000000, overhead := 20, isolation := true, devices, links, streams, windows, tas := 128, ports }

-- `native_decide` compiles the rules and runs them (fast); Lean's compiler is then trusted too. To let only
-- Lean's kernel check it (slower), write instead:
--   set_option maxRecDepth 100000 in
--   theorem certified : Valid net := by decide +kernel
/-- The network is well formed and the schedule satisfies rules R1–R10 and its gate lists G1–G6 of the AutoTSN schedule specification. -/
theorem certified : Valid net := by native_decide

/-- One cycle is enough (specification §5): in every cycle `q`, every frame `k` of every stream meets the queue
bound (R6), its latency limit (R7) and, if it must, its own period `q·n + k` (R9). -/
theorem certified_every_cycle (i : Nat) (s : AutoTSN.Stream) (hs : (i, s) ∈ indexed net.streams) (q k : Nat)
    (hk : k < frames net s) :
    r6 s (tripAt net i s q k) = true ∧ r7 net s (tripAt net i s q k) = true ∧
      r9At net s (q * frames net s + k) (tripAt net i s q k) = true :=
  every_cycle net certified i s hs q k hk

/-- The window rules over all cycles (specification §5): every occurrence of a window lies in its cycle and is as
long as its frame (R3), every cycle has one per frame on every hop (R2), no two on one link direction overlap (R4),
and on the first and the last hop consecutive openings, across cycles too, are `T ± J` apart (R8). -/
theorem certified_window_rules : WindowRulesEveryCycle net := window_rules_every_cycle net certified

/-- Queue isolation in every cycle (specification §5, R10): frames of different streams never share an egress
queue, whatever cycles they are sent in. -/
theorem certified_isolation (i : Nat) (s : AutoTSN.Stream) (hs : (i, s) ∈ indexed net.streams)
    (i' : Nat) (s' : AutoTSN.Stream) (hs' : (i', s') ∈ indexed net.streams) (hne : i ≠ i')
    (q k q' k' : Nat) (hk : k < frames net s) (hk' : k' < frames net s')
    (x : Stay) (hx : x ∈ staysAt net i s q k) (y : Stay) (hy : y ∈ staysAt net i' s' q' k')
    (hsrc : x.src = y.src) (hdst : x.dst = y.dst) : conflict x.a x.b y.a y.b = false :=
  isolation_every_cycle net certified rfl i s hs i' s' hs' hne q k q' k' hk hk' x hx y hy hsrc hdst

/-- Freedom from interference under IEEE 802.1Qci / PSFP: any frame of stream `i`
whose ingress-filtered stay `[fa, fb)` lies within its nominal stay never shares a queue with another stream. -/
theorem certified_psfp_isolation (i : Nat) (s : AutoTSN.Stream) (hs : (i, s) ∈ indexed net.streams)
    (i' : Nat) (s' : AutoTSN.Stream) (hs' : (i', s') ∈ indexed net.streams) (hne : i ≠ i')
    (q k q' k' : Nat) (hk : k < frames net s) (hk' : k' < frames net s')
    (x : Stay) (hx : x ∈ staysAt net i s q k) (fa fb : Int) (hsub : SubStay fa fb x.a x.b)
    (y : Stay) (hy : y ∈ staysAt net i' s' q' k')
    (hsrc : x.src = y.src) (hdst : x.dst = y.dst) : conflict fa fb y.a y.b = false :=
  psfp_bounded_stay_no_interference net certified rfl i s hs i' s' hs' hne q k q' k' hk hk' x hx fa fb hsub y hy hsrc hdst

-- What the proof relies on: `propext`, `Classical.choice` and `Quot.sound` are Lean's standard axioms; an entry
-- ending in `native_decide.ax_…` stands for the compiled evaluation (Lean's compiler is trusted too); `sorryAx`
-- means the theorem was not proven.
#print axioms certified
#print axioms certified_every_cycle
#print axioms certified_window_rules
#print axioms certified_isolation
#print axioms certified_psfp_isolation
