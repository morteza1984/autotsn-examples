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
Network: Digital substation
SHA-256 of the certificate inputs: c7322a4c2f71b9deb8c70cbcc6b0da162b640d6e4824374d09ebe75a8e875de1
Devices: 26, cables: 26, streams: 47, windows: 349. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- SW-ST
  ⟨1000, 1000⟩, -- CC-1
  ⟨1000, 1000⟩, -- SRV-1
  ⟨1000, 1000⟩, -- IED-BB
  ⟨1000, 1000⟩, -- RTU-1
  ⟨1000, 1000⟩, -- SW-B1
  ⟨1000, 1000⟩, -- IED-1A
  ⟨1000, 1000⟩, -- IED-1B
  ⟨1000, 1000⟩, -- BAY-1
  ⟨1000, 1000⟩, -- MU-1
  ⟨1000, 1000⟩, -- CB-1
  ⟨1000, 1000⟩, -- MTR-1
  ⟨1000, 1000⟩, -- SW-B2
  ⟨1000, 1000⟩, -- IED-2A
  ⟨1000, 1000⟩, -- IED-2B
  ⟨1000, 1000⟩, -- BAY-2
  ⟨1000, 1000⟩, -- MU-2
  ⟨1000, 1000⟩, -- CB-2
  ⟨1000, 1000⟩, -- MTR-2
  ⟨1000, 1000⟩, -- SW-B3
  ⟨1000, 1000⟩, -- IED-3A
  ⟨1000, 1000⟩, -- IED-3B
  ⟨1000, 1000⟩, -- BAY-3
  ⟨1000, 1000⟩, -- MU-3
  ⟨1000, 1000⟩, -- CB-3
  ⟨1000, 1000⟩ -- INV-3
]

def links : List AutoTSN.Link := [
  ⟨1, 0, 1000, 100⟩,
  ⟨2, 0, 1000, 100⟩,
  ⟨4, 0, 1000, 100⟩,
  ⟨3, 0, 1000, 100⟩,
  ⟨6, 5, 1000, 50⟩,
  ⟨7, 5, 1000, 50⟩,
  ⟨8, 5, 100, 50⟩,
  ⟨9, 5, 100, 600⟩,
  ⟨10, 5, 100, 600⟩,
  ⟨11, 5, 100, 150⟩,
  ⟨13, 12, 1000, 50⟩,
  ⟨14, 12, 1000, 50⟩,
  ⟨15, 12, 100, 50⟩,
  ⟨16, 12, 100, 600⟩,
  ⟨17, 12, 100, 600⟩,
  ⟨18, 12, 100, 150⟩,
  ⟨20, 19, 1000, 50⟩,
  ⟨21, 19, 1000, 50⟩,
  ⟨22, 19, 100, 50⟩,
  ⟨23, 19, 100, 600⟩,
  ⟨24, 19, 100, 600⟩,
  ⟨25, 19, 100, 1000⟩,
  ⟨0, 5, 1000, 750⟩,
  ⟨5, 12, 1000, 300⟩,
  ⟨12, 19, 1000, 300⟩,
  ⟨19, 0, 1000, 750⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [9, 5, 6] },
  -- S2
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [9, 5, 7] },
  -- S3
  { size := 160, period := 250000, latency := 200000, jitter := 5000, within := true, route := [9, 5, 0, 3] },
  -- S4
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [16, 12, 13] },
  -- S5
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [16, 12, 14] },
  -- S6
  { size := 160, period := 250000, latency := 200000, jitter := 5000, within := true, route := [16, 12, 5, 0, 3] },
  -- S7
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [23, 19, 20] },
  -- S8
  { size := 160, period := 250000, latency := 150000, jitter := 5000, within := true, route := [23, 19, 21] },
  -- S9
  { size := 160, period := 250000, latency := 200000, jitter := 5000, within := true, route := [23, 19, 0, 3] },
  -- S10
  { size := 160, period := 250000, latency := 250000, jitter := 20000, within := true, route := [9, 5, 11] },
  -- S11
  { size := 160, period := 250000, latency := 250000, jitter := 20000, within := true, route := [16, 12, 18] },
  -- S12
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [6, 5, 10] },
  -- S13
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [7, 5, 10] },
  -- S14
  { size := 200, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [3, 0, 5, 10] },
  -- S15
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [10, 5, 6] },
  -- S16
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [10, 5, 8] },
  -- S17
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [8, 5, 10] },
  -- S18
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [6, 5, 0, 3] },
  -- S19
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 5, 8] },
  -- S20
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [8, 5, 0, 1] },
  -- S21
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [6, 5, 0, 2] },
  -- S22
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [13, 12, 17] },
  -- S23
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [14, 12, 17] },
  -- S24
  { size := 200, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [3, 0, 5, 12, 17] },
  -- S25
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [17, 12, 13] },
  -- S26
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [17, 12, 15] },
  -- S27
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [15, 12, 17] },
  -- S28
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [13, 12, 5, 0, 3] },
  -- S29
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 5, 12, 15] },
  -- S30
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [15, 12, 5, 0, 1] },
  -- S31
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [13, 12, 5, 0, 2] },
  -- S32
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [20, 19, 24] },
  -- S33
  { size := 200, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [21, 19, 24] },
  -- S34
  { size := 200, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [3, 0, 19, 24] },
  -- S35
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [24, 19, 20] },
  -- S36
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [24, 19, 22] },
  -- S37
  { size := 200, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [22, 19, 24] },
  -- S38
  { size := 200, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [20, 19, 0, 3] },
  -- S39
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 19, 22] },
  -- S40
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [22, 19, 0, 1] },
  -- S41
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [20, 19, 0, 2] },
  -- S42
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [11, 5, 0, 2] },
  -- S43
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [18, 12, 5, 0, 2] },
  -- S44
  { size := 128, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [1, 0, 19, 25] },
  -- S45
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [25, 19, 0, 1] },
  -- S46
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 4] },
  -- S47
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [4, 0, 1] }
]

def windows0 : List AutoTSN.Window := [
  ⟨16, 8, 5, 37960, 55560⟩,
  ⟨19, 8, 5, 55560, 98120⟩,
  ⟨26, 15, 12, 37960, 55560⟩,
  ⟨29, 15, 12, 55560, 98120⟩,
  ⟨36, 22, 19, 39720, 57320⟩,
  ⟨39, 22, 19, 68116, 110676⟩,
  ⟨14, 10, 5, 2800, 20400⟩,
  ⟨15, 10, 5, 20400, 38000⟩,
  ⟨14, 10, 5, 1002800, 1020400⟩,
  ⟨24, 17, 12, 2800, 20400⟩,
  ⟨25, 17, 12, 20400, 38000⟩,
  ⟨24, 17, 12, 1002800, 1020400⟩,
  ⟨34, 24, 19, 2800, 20400⟩,
  ⟨35, 24, 19, 20400, 38000⟩,
  ⟨34, 24, 19, 1002800, 1020400⟩,
  ⟨43, 1, 0, 1000, 2184⟩,
  ⟨28, 1, 0, 2184, 4392⟩,
  ⟨38, 1, 0, 4976, 7184⟩,
  ⟨18, 1, 0, 7184, 9392⟩,
  ⟨45, 1, 0, 9392, 17552⟩,
  ⟨43, 1, 0, 1001000, 1002184⟩,
  ⟨11, 6, 5, 1000, 2760⟩,
  ⟨17, 6, 5, 2760, 4520⟩,
  ⟨20, 6, 5, 7820, 19980⟩,
  ⟨11, 6, 5, 1001000, 1002760⟩,
  ⟨17, 6, 5, 1002760, 1004520⟩,
  ⟨12, 7, 5, 18600, 20360⟩,
  ⟨12, 7, 5, 1018600, 1020360⟩,
  ⟨21, 13, 12, 1000, 2760⟩,
  ⟨27, 13, 12, 2760, 4520⟩,
  ⟨30, 13, 12, 4520, 16680⟩,
  ⟨21, 13, 12, 1001000, 1002760⟩,
  ⟨27, 13, 12, 1002760, 1004520⟩,
  ⟨22, 14, 12, 18600, 20360⟩,
  ⟨22, 14, 12, 1018600, 1020360⟩,
  ⟨31, 20, 19, 1000, 2760⟩,
  ⟨37, 20, 19, 12820, 14580⟩,
  ⟨40, 20, 19, 52330, 64490⟩,
  ⟨31, 20, 19, 1001000, 1002760⟩,
  ⟨37, 20, 19, 1012820, 1014580⟩,
  ⟨32, 21, 19, 18600, 20360⟩,
  ⟨32, 21, 19, 1018600, 1020360⟩,
  ⟨23, 3, 0, 25580, 27340⟩,
  ⟨13, 3, 0, 30640, 32400⟩,
  ⟨33, 3, 0, 32400, 34160⟩,
  ⟨23, 3, 0, 1025580, 1027340⟩,
  ⟨13, 3, 0, 1030640, 1032400⟩,
  ⟨33, 3, 0, 1032400, 1034160⟩,
  ⟨44, 25, 19, 53620, 75700⟩,
  ⟨44, 25, 19, 1053620, 1075700⟩,
  ⟨41, 11, 5, 21830, 64390⟩,
  ⟨42, 18, 12, 34338, 76898⟩,
  ⟨0, 9, 5, 1000, 15400⟩,
  ⟨1, 9, 5, 15400, 29800⟩,
  ⟨2, 9, 5, 39540, 53940⟩,
  ⟨9, 9, 5, 53940, 68340⟩,
  ⟨0, 9, 5, 251000, 265400⟩,
  ⟨1, 9, 5, 265400, 279800⟩,
  ⟨2, 9, 5, 289540, 303940⟩,
  ⟨9, 9, 5, 303940, 318340⟩,
  ⟨0, 9, 5, 501000, 515400⟩,
  ⟨1, 9, 5, 515400, 529800⟩,
  ⟨2, 9, 5, 539540, 553940⟩,
  ⟨9, 9, 5, 553940, 568340⟩,
  ⟨0, 9, 5, 751000, 765400⟩,
  ⟨1, 9, 5, 765400, 779800⟩,
  ⟨2, 9, 5, 789540, 803940⟩,
  ⟨9, 9, 5, 803940, 818340⟩,
  ⟨0, 9, 5, 1001000, 1015400⟩,
  ⟨1, 9, 5, 1015400, 1029800⟩,
  ⟨2, 9, 5, 1039540, 1053940⟩,
  ⟨9, 9, 5, 1053940, 1068340⟩,
  ⟨0, 9, 5, 1251000, 1265400⟩,
  ⟨1, 9, 5, 1265400, 1279800⟩,
  ⟨2, 9, 5, 1289540, 1303940⟩,
  ⟨9, 9, 5, 1303940, 1318340⟩,
  ⟨0, 9, 5, 1501000, 1515400⟩,
  ⟨1, 9, 5, 1515400, 1529800⟩,
  ⟨2, 9, 5, 1539540, 1553940⟩,
  ⟨9, 9, 5, 1553940, 1568340⟩,
  ⟨0, 9, 5, 1751000, 1765400⟩,
  ⟨1, 9, 5, 1765400, 1779800⟩,
  ⟨2, 9, 5, 1789540, 1803940⟩,
  ⟨9, 9, 5, 1803940, 1818340⟩,
  ⟨3, 16, 12, 1000, 15400⟩,
  ⟨4, 16, 12, 15400, 29800⟩,
  ⟨5, 16, 12, 29800, 44200⟩,
  ⟨10, 16, 12, 44200, 58600⟩,
  ⟨3, 16, 12, 251000, 265400⟩,
  ⟨4, 16, 12, 265400, 279800⟩,
  ⟨5, 16, 12, 279800, 294200⟩,
  ⟨10, 16, 12, 294200, 308600⟩,
  ⟨3, 16, 12, 501000, 515400⟩,
  ⟨4, 16, 12, 515400, 529800⟩,
  ⟨5, 16, 12, 529800, 544200⟩,
  ⟨10, 16, 12, 544200, 558600⟩,
  ⟨3, 16, 12, 751000, 765400⟩,
  ⟨4, 16, 12, 765400, 779800⟩,
  ⟨5, 16, 12, 779800, 794200⟩,
  ⟨10, 16, 12, 794200, 808600⟩,
  ⟨3, 16, 12, 1001000, 1015400⟩,
  ⟨4, 16, 12, 1015400, 1029800⟩,
  ⟨5, 16, 12, 1029800, 1044200⟩,
  ⟨10, 16, 12, 1044200, 1058600⟩,
  ⟨3, 16, 12, 1251000, 1265400⟩,
  ⟨4, 16, 12, 1265400, 1279800⟩,
  ⟨5, 16, 12, 1279800, 1294200⟩,
  ⟨10, 16, 12, 1294200, 1308600⟩,
  ⟨3, 16, 12, 1501000, 1515400⟩,
  ⟨4, 16, 12, 1515400, 1529800⟩,
  ⟨5, 16, 12, 1529800, 1544200⟩,
  ⟨10, 16, 12, 1544200, 1558600⟩,
  ⟨3, 16, 12, 1751000, 1765400⟩,
  ⟨4, 16, 12, 1765400, 1779800⟩,
  ⟨5, 16, 12, 1779800, 1794200⟩,
  ⟨10, 16, 12, 1794200, 1808600⟩,
  ⟨6, 23, 19, 1000, 15400⟩,
  ⟨7, 23, 19, 15400, 29800⟩,
  ⟨8, 23, 19, 44540, 58940⟩,
  ⟨6, 23, 19, 251000, 265400⟩,
  ⟨7, 23, 19, 265400, 279800⟩,
  ⟨8, 23, 19, 294540, 308940⟩,
  ⟨6, 23, 19, 501000, 515400⟩,
  ⟨7, 23, 19, 515400, 529800⟩,
  ⟨8, 23, 19, 544540, 558940⟩,
  ⟨6, 23, 19, 751000, 765400⟩,
  ⟨7, 23, 19, 765400, 779800⟩,
  ⟨8, 23, 19, 794540, 808940⟩,
  ⟨6, 23, 19, 1001000, 1015400⟩,
  ⟨7, 23, 19, 1015400, 1029800⟩,
  ⟨8, 23, 19, 1044540, 1058940⟩,
  ⟨6, 23, 19, 1251000, 1265400⟩,
  ⟨7, 23, 19, 1265400, 1279800⟩,
  ⟨8, 23, 19, 1294540, 1308940⟩,
  ⟨6, 23, 19, 1501000, 1515400⟩,
  ⟨7, 23, 19, 1515400, 1529800⟩,
  ⟨8, 23, 19, 1544540, 1558940⟩,
  ⟨6, 23, 19, 1751000, 1765400⟩,
  ⟨7, 23, 19, 1765400, 1779800⟩,
  ⟨8, 23, 19, 1794540, 1808940⟩,
  ⟨46, 4, 0, 1000, 5256⟩,
  ⟨18, 5, 8, 18450, 40530⟩,
  ⟨15, 5, 8, 41600, 59200⟩,
  ⟨11, 5, 10, 5810, 23410⟩,
  ⟨12, 5, 10, 23410, 41010⟩,
  ⟨13, 5, 10, 41010, 58610⟩,
  ⟨16, 5, 10, 58610, 76210⟩,
  ⟨11, 5, 10, 1005810, 1023410⟩,
  ⟨12, 5, 10, 1023410, 1041010⟩,
  ⟨13, 5, 10, 1041010, 1058610⟩,
  ⟨0, 5, 6, 19000, 20440⟩,
  ⟨14, 5, 6, 24000, 25760⟩,
  ⟨0, 5, 6, 269000, 270440⟩,
  ⟨0, 5, 6, 519000, 520440⟩,
  ⟨0, 5, 6, 769000, 770440⟩,
  ⟨0, 5, 6, 1019000, 1020440⟩,
  ⟨14, 5, 6, 1024000, 1025760⟩,
  ⟨0, 5, 6, 1269000, 1270440⟩,
  ⟨0, 5, 6, 1519000, 1520440⟩,
  ⟨0, 5, 6, 1769000, 1770440⟩,
  ⟨1, 5, 7, 33400, 34840⟩,
  ⟨1, 5, 7, 283400, 284840⟩,
  ⟨1, 5, 7, 533400, 534840⟩,
  ⟨1, 5, 7, 783400, 784840⟩,
  ⟨1, 5, 7, 1033400, 1034840⟩,
  ⟨1, 5, 7, 1283400, 1284840⟩,
  ⟨1, 5, 7, 1533400, 1534840⟩,
  ⟨1, 5, 7, 1783400, 1784840⟩,
  ⟨9, 5, 11, 71940, 86340⟩,
  ⟨9, 5, 11, 321940, 336340⟩,
  ⟨9, 5, 11, 571940, 586340⟩,
  ⟨9, 5, 11, 821940, 836340⟩,
  ⟨9, 5, 11, 1071940, 1086340⟩,
  ⟨9, 5, 11, 1321940, 1336340⟩,
  ⟨9, 5, 11, 1571940, 1586340⟩,
  ⟨9, 5, 11, 1821940, 1836340⟩,
  ⟨28, 5, 12, 13450, 15658⟩,
  ⟨23, 5, 12, 35950, 37710⟩,
  ⟨23, 5, 12, 1035950, 1037710⟩,
  ⟨17, 5, 0, 7570, 9330⟩,
  ⟨27, 5, 0, 12630, 14390⟩,
  ⟨20, 5, 0, 23030, 35190⟩,
  ⟨30, 5, 0, 35190, 47350⟩,
  ⟨5, 5, 0, 52540, 53980⟩,
  ⟨2, 5, 0, 57540, 58980⟩,
  ⟨41, 5, 0, 67540, 71796⟩,
  ⟨42, 5, 0, 87604, 91860⟩,
  ⟨19, 5, 0, 101170, 105426⟩,
  ⟨29, 5, 0, 108726, 112982⟩,
  ⟨5, 5, 0, 302540, 303980⟩,
  ⟨2, 5, 0, 307540, 308980⟩,
  ⟨5, 5, 0, 552540, 553980⟩,
  ⟨2, 5, 0, 557540, 558980⟩,
  ⟨5, 5, 0, 802540, 803980⟩,
  ⟨2, 5, 0, 807540, 808980⟩,
  ⟨17, 5, 0, 1007570, 1009330⟩,
  ⟨27, 5, 0, 1012630, 1014390⟩,
  ⟨5, 5, 0, 1052540, 1053980⟩,
  ⟨2, 5, 0, 1057540, 1058980⟩,
  ⟨5, 5, 0, 1302540, 1303980⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨2, 5, 0, 1307540, 1308980⟩,
  ⟨5, 5, 0, 1552540, 1553980⟩,
  ⟨2, 5, 0, 1557540, 1558980⟩,
  ⟨5, 5, 0, 1802540, 1803980⟩,
  ⟨2, 5, 0, 1807540, 1808980⟩,
  ⟨28, 12, 15, 18958, 41038⟩,
  ⟨25, 12, 15, 41600, 59200⟩,
  ⟨21, 12, 17, 5810, 23410⟩,
  ⟨22, 12, 17, 23410, 41010⟩,
  ⟨23, 12, 17, 41010, 58610⟩,
  ⟨26, 12, 17, 58610, 76210⟩,
  ⟨21, 12, 17, 1005810, 1023410⟩,
  ⟨22, 12, 17, 1023410, 1041010⟩,
  ⟨23, 12, 17, 1041010, 1058610⟩,
  ⟨3, 12, 13, 19000, 20440⟩,
  ⟨24, 12, 13, 24000, 25760⟩,
  ⟨3, 12, 13, 269000, 270440⟩,
  ⟨3, 12, 13, 519000, 520440⟩,
  ⟨3, 12, 13, 769000, 770440⟩,
  ⟨3, 12, 13, 1019000, 1020440⟩,
  ⟨24, 12, 13, 1024000, 1025760⟩,
  ⟨3, 12, 13, 1269000, 1270440⟩,
  ⟨3, 12, 13, 1519000, 1520440⟩,
  ⟨3, 12, 13, 1769000, 1770440⟩,
  ⟨4, 12, 14, 33400, 34840⟩,
  ⟨4, 12, 14, 283400, 284840⟩,
  ⟨4, 12, 14, 533400, 534840⟩,
  ⟨4, 12, 14, 783400, 784840⟩,
  ⟨4, 12, 14, 1033400, 1034840⟩,
  ⟨4, 12, 14, 1283400, 1284840⟩,
  ⟨4, 12, 14, 1533400, 1534840⟩,
  ⟨4, 12, 14, 1783400, 1784840⟩,
  ⟨10, 12, 18, 62200, 76600⟩,
  ⟨10, 12, 18, 312200, 326600⟩,
  ⟨10, 12, 18, 562200, 576600⟩,
  ⟨10, 12, 18, 812200, 826600⟩,
  ⟨10, 12, 18, 1062200, 1076600⟩,
  ⟨10, 12, 18, 1312200, 1326600⟩,
  ⟨10, 12, 18, 1562200, 1576600⟩,
  ⟨10, 12, 18, 1812200, 1826600⟩,
  ⟨27, 12, 5, 7570, 9330⟩,
  ⟨30, 12, 5, 19730, 31890⟩,
  ⟨5, 12, 5, 47800, 49240⟩,
  ⟨42, 12, 5, 80048, 84304⟩,
  ⟨29, 12, 5, 101170, 105426⟩,
  ⟨5, 12, 5, 297800, 299240⟩,
  ⟨5, 12, 5, 547800, 549240⟩,
  ⟨5, 12, 5, 797800, 799240⟩,
  ⟨27, 12, 5, 1007570, 1009330⟩,
  ⟨5, 12, 5, 1047800, 1049240⟩,
  ⟨5, 12, 5, 1297800, 1299240⟩,
  ⟨5, 12, 5, 1547800, 1549240⟩,
  ⟨5, 12, 5, 1797800, 1799240⟩,
  ⟨38, 19, 22, 16242, 38322⟩,
  ⟨35, 19, 22, 41600, 59200⟩,
  ⟨31, 19, 24, 5810, 23410⟩,
  ⟨32, 19, 24, 23410, 41010⟩,
  ⟨33, 19, 24, 42770, 60370⟩,
  ⟨36, 19, 24, 60370, 77970⟩,
  ⟨31, 19, 24, 1005810, 1023410⟩,
  ⟨32, 19, 24, 1023410, 1041010⟩,
  ⟨33, 19, 24, 1042770, 1060370⟩,
  ⟨6, 19, 20, 19000, 20440⟩,
  ⟨34, 19, 20, 24000, 25760⟩,
  ⟨6, 19, 20, 269000, 270440⟩,
  ⟨6, 19, 20, 519000, 520440⟩,
  ⟨6, 19, 20, 769000, 770440⟩,
  ⟨6, 19, 20, 1019000, 1020440⟩,
  ⟨34, 19, 20, 1024000, 1025760⟩,
  ⟨6, 19, 20, 1269000, 1270440⟩,
  ⟨6, 19, 20, 1519000, 1520440⟩,
  ⟨6, 19, 20, 1769000, 1770440⟩,
  ⟨7, 19, 21, 33400, 34840⟩,
  ⟨7, 19, 21, 283400, 284840⟩,
  ⟨7, 19, 21, 533400, 534840⟩,
  ⟨7, 19, 21, 783400, 784840⟩,
  ⟨7, 19, 21, 1033400, 1034840⟩,
  ⟨7, 19, 21, 1283400, 1284840⟩,
  ⟨7, 19, 21, 1533400, 1534840⟩,
  ⟨7, 19, 21, 1783400, 1784840⟩,
  ⟨43, 19, 25, 10218, 22058⟩,
  ⟨43, 19, 25, 1010218, 1022058⟩,
  ⟨37, 19, 0, 17630, 19390⟩,
  ⟨8, 19, 0, 62540, 63980⟩,
  ⟨40, 19, 0, 67540, 79700⟩,
  ⟨44, 19, 0, 79700, 81908⟩,
  ⟨39, 19, 0, 113726, 117982⟩,
  ⟨8, 19, 0, 312540, 313980⟩,
  ⟨8, 19, 0, 562540, 563980⟩,
  ⟨8, 19, 0, 812540, 813980⟩,
  ⟨37, 19, 0, 1017630, 1019390⟩,
  ⟨8, 19, 0, 1062540, 1063980⟩,
  ⟨44, 19, 0, 1079700, 1081908⟩,
  ⟨8, 19, 0, 1312540, 1313980⟩,
  ⟨8, 19, 0, 1562540, 1563980⟩,
  ⟨8, 19, 0, 1812540, 1813980⟩,
  ⟨46, 0, 1, 8356, 12612⟩,
  ⟨44, 0, 1, 85658, 87866⟩,
  ⟨19, 0, 1, 109176, 113432⟩,
  ⟨29, 0, 1, 116732, 120988⟩,
  ⟨39, 0, 1, 121732, 125988⟩,
  ⟨44, 0, 1, 1085658, 1087866⟩,
  ⟨17, 0, 3, 13080, 14840⟩,
  ⟨27, 0, 3, 18140, 19900⟩,
  ⟨37, 0, 3, 23140, 24900⟩,
  ⟨5, 0, 3, 57730, 59170⟩,
  ⟨2, 0, 3, 62730, 64170⟩,
  ⟨8, 0, 3, 67730, 69170⟩,
  ⟨5, 0, 3, 307730, 309170⟩,
  ⟨2, 0, 3, 312730, 314170⟩,
  ⟨8, 0, 3, 317730, 319170⟩,
  ⟨5, 0, 3, 557730, 559170⟩,
  ⟨2, 0, 3, 562730, 564170⟩,
  ⟨8, 0, 3, 567730, 569170⟩,
  ⟨5, 0, 3, 807730, 809170⟩,
  ⟨2, 0, 3, 812730, 814170⟩,
  ⟨8, 0, 3, 817730, 819170⟩,
  ⟨17, 0, 3, 1013080, 1014840⟩,
  ⟨27, 0, 3, 1018140, 1019900⟩,
  ⟨37, 0, 3, 1023140, 1024900⟩,
  ⟨5, 0, 3, 1057730, 1059170⟩,
  ⟨2, 0, 3, 1062730, 1064170⟩,
  ⟨8, 0, 3, 1067730, 1069170⟩,
  ⟨5, 0, 3, 1307730, 1309170⟩,
  ⟨2, 0, 3, 1312730, 1314170⟩,
  ⟨8, 0, 3, 1317730, 1319170⟩,
  ⟨5, 0, 3, 1557730, 1559170⟩,
  ⟨2, 0, 3, 1562730, 1564170⟩,
  ⟨8, 0, 3, 1567730, 1569170⟩,
  ⟨5, 0, 3, 1807730, 1809170⟩,
  ⟨2, 0, 3, 1812730, 1814170⟩,
  ⟨8, 0, 3, 1817730, 1819170⟩,
  ⟨45, 0, 4, 20652, 28812⟩,
  ⟨20, 0, 2, 38940, 51100⟩,
  ⟨30, 0, 2, 51100, 63260⟩,
  ⟨41, 0, 2, 75546, 79802⟩,
  ⟨40, 0, 2, 83450, 95610⟩,
  ⟨42, 0, 2, 95610, 99866⟩,
  ⟨28, 0, 5, 7492, 9700⟩,
  ⟨18, 0, 5, 12492, 14700⟩,
  ⟨23, 0, 5, 30440, 32200⟩,
  ⟨13, 0, 5, 35500, 37260⟩,
  ⟨23, 0, 5, 1030440, 1032200⟩,
  ⟨13, 0, 5, 1035500, 1037260⟩,
  ⟨43, 0, 19, 5284, 6468⟩,
  ⟨38, 0, 19, 10284, 12492⟩,
  ⟨33, 0, 19, 37260, 39020⟩,
  ⟨43, 0, 19, 1005284, 1006468⟩,
  ⟨33, 0, 19, 1037260, 1039020⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1

def ports0 : List AutoTSN.Port := [
  -- BAY-1-p0
  { src := 8, dst := 5, base := 0, entries := [⟨0, 37960, 0⟩, ⟨37960, 98120, 128⟩, ⟨98120, 1914600, 127⟩, ⟨1914600, 2000000, 0⟩] },
  -- BAY-2-p0
  { src := 15, dst := 12, base := 0, entries := [⟨0, 37960, 0⟩, ⟨37960, 98120, 128⟩, ⟨98120, 1914600, 127⟩, ⟨1914600, 2000000, 0⟩] },
  -- BAY-3-p0
  { src := 22, dst := 19, base := 0, entries := [⟨0, 39720, 0⟩, ⟨39720, 57320, 128⟩, ⟨57320, 68116, 0⟩, ⟨68116, 110676, 128⟩, ⟨110676, 1916360, 127⟩, ⟨1916360, 2000000, 0⟩] },
  -- CB-1-p0
  { src := 10, dst := 5, base := 0, entries := [⟨0, 2800, 0⟩, ⟨2800, 38000, 128⟩, ⟨38000, 879440, 127⟩, ⟨879440, 1002800, 0⟩, ⟨1002800, 1020400, 128⟩, ⟨1020400, 1879440, 127⟩, ⟨1879440, 2000000, 0⟩] },
  -- CB-2-p0
  { src := 17, dst := 12, base := 0, entries := [⟨0, 2800, 0⟩, ⟨2800, 38000, 128⟩, ⟨38000, 879440, 127⟩, ⟨879440, 1002800, 0⟩, ⟨1002800, 1020400, 128⟩, ⟨1020400, 1879440, 127⟩, ⟨1879440, 2000000, 0⟩] },
  -- CB-3-p0
  { src := 24, dst := 19, base := 0, entries := [⟨0, 2800, 0⟩, ⟨2800, 38000, 128⟩, ⟨38000, 879440, 127⟩, ⟨879440, 1002800, 0⟩, ⟨1002800, 1020400, 128⟩, ⟨1020400, 1879440, 127⟩, ⟨1879440, 2000000, 0⟩] },
  -- CC-1-p1
  { src := 1, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 4392, 128⟩, ⟨4392, 4976, 0⟩, ⟨4976, 17552, 128⟩, ⟨17552, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002184, 128⟩, ⟨1002184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- IED-1A-p1
  { src := 6, dst := 5, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 4520, 128⟩, ⟨4520, 7820, 0⟩, ⟨7820, 19980, 128⟩, ⟨19980, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1004520, 128⟩, ⟨1004520, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- IED-1B-p1
  { src := 7, dst := 5, base := 0, entries := [⟨0, 6264, 127⟩, ⟨6264, 18600, 0⟩, ⟨18600, 20360, 128⟩, ⟨20360, 1006264, 127⟩, ⟨1006264, 1018600, 0⟩, ⟨1018600, 1020360, 128⟩, ⟨1020360, 2000000, 127⟩] },
  -- IED-2A-p1
  { src := 13, dst := 12, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 16680, 128⟩, ⟨16680, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1004520, 128⟩, ⟨1004520, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- IED-2B-p1
  { src := 14, dst := 12, base := 0, entries := [⟨0, 6264, 127⟩, ⟨6264, 18600, 0⟩, ⟨18600, 20360, 128⟩, ⟨20360, 1006264, 127⟩, ⟨1006264, 1018600, 0⟩, ⟨1018600, 1020360, 128⟩, ⟨1020360, 2000000, 127⟩] },
  -- IED-3A-p1
  { src := 20, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2760, 128⟩, ⟨2760, 12820, 0⟩, ⟨12820, 14580, 128⟩, ⟨14580, 39994, 127⟩, ⟨39994, 52330, 0⟩, ⟨52330, 64490, 128⟩, ⟨64490, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002760, 128⟩, ⟨1002760, 1012820, 0⟩, ⟨1012820, 1014580, 128⟩, ⟨1014580, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- IED-3B-p1
  { src := 21, dst := 19, base := 0, entries := [⟨0, 6264, 127⟩, ⟨6264, 18600, 0⟩, ⟨18600, 20360, 128⟩, ⟨20360, 1006264, 127⟩, ⟨1006264, 1018600, 0⟩, ⟨1018600, 1020360, 128⟩, ⟨1020360, 2000000, 127⟩] },
  -- IED-BB-p1
  { src := 3, dst := 0, base := 0, entries := [⟨0, 13244, 127⟩, ⟨13244, 25580, 0⟩, ⟨25580, 27340, 128⟩, ⟨27340, 30640, 0⟩, ⟨30640, 34160, 128⟩, ⟨34160, 1013244, 127⟩, ⟨1013244, 1025580, 0⟩, ⟨1025580, 1027340, 128⟩, ⟨1027340, 1030640, 0⟩, ⟨1030640, 1034160, 128⟩, ⟨1034160, 2000000, 127⟩] },
  -- INV-3-p0
  { src := 25, dst := 19, base := 0, entries := [⟨0, 53620, 0⟩, ⟨53620, 75700, 128⟩, ⟨75700, 930260, 127⟩, ⟨930260, 1053620, 0⟩, ⟨1053620, 1075700, 128⟩, ⟨1075700, 1930260, 127⟩, ⟨1930260, 2000000, 0⟩] },
  -- MTR-1-p0
  { src := 11, dst := 5, base := 0, entries := [⟨0, 21830, 0⟩, ⟨21830, 64390, 128⟩, ⟨64390, 1898470, 127⟩, ⟨1898470, 2000000, 0⟩] },
  -- MTR-2-p0
  { src := 18, dst := 12, base := 0, entries := [⟨0, 34338, 0⟩, ⟨34338, 76898, 128⟩, ⟨76898, 1910978, 127⟩, ⟨1910978, 2000000, 0⟩] },
  -- MU-1-p0
  { src := 9, dst := 5, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 29800, 128⟩, ⟨29800, 39540, 0⟩, ⟨39540, 68340, 128⟩, ⟨68340, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 279800, 128⟩, ⟨279800, 289540, 0⟩, ⟨289540, 318340, 128⟩, ⟨318340, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 529800, 128⟩, ⟨529800, 539540, 0⟩, ⟨539540, 568340, 128⟩, ⟨568340, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 779800, 128⟩, ⟨779800, 789540, 0⟩, ⟨789540, 818340, 128⟩, ⟨818340, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1029800, 128⟩, ⟨1029800, 1039540, 0⟩, ⟨1039540, 1068340, 128⟩, ⟨1068340, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1279800, 128⟩, ⟨1279800, 1289540, 0⟩, ⟨1289540, 1318340, 128⟩, ⟨1318340, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1529800, 128⟩, ⟨1529800, 1539540, 0⟩, ⟨1539540, 1568340, 128⟩, ⟨1568340, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1779800, 128⟩, ⟨1779800, 1789540, 0⟩, ⟨1789540, 1818340, 128⟩, ⟨1818340, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- MU-2-p0
  { src := 16, dst := 12, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 58600, 128⟩, ⟨58600, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 308600, 128⟩, ⟨308600, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 558600, 128⟩, ⟨558600, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 808600, 128⟩, ⟨808600, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1058600, 128⟩, ⟨1058600, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1308600, 128⟩, ⟨1308600, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1558600, 128⟩, ⟨1558600, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1808600, 128⟩, ⟨1808600, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- MU-3-p0
  { src := 23, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 29800, 128⟩, ⟨29800, 44540, 0⟩, ⟨44540, 58940, 128⟩, ⟨58940, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 279800, 128⟩, ⟨279800, 294540, 0⟩, ⟨294540, 308940, 128⟩, ⟨308940, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 529800, 128⟩, ⟨529800, 544540, 0⟩, ⟨544540, 558940, 128⟩, ⟨558940, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 779800, 128⟩, ⟨779800, 794540, 0⟩, ⟨794540, 808940, 128⟩, ⟨808940, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1029800, 128⟩, ⟨1029800, 1044540, 0⟩, ⟨1044540, 1058940, 128⟩, ⟨1058940, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1279800, 128⟩, ⟨1279800, 1294540, 0⟩, ⟨1294540, 1308940, 128⟩, ⟨1308940, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1529800, 128⟩, ⟨1529800, 1544540, 0⟩, ⟨1544540, 1558940, 128⟩, ⟨1558940, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1779800, 128⟩, ⟨1779800, 1794540, 0⟩, ⟨1794540, 1808940, 128⟩, ⟨1808940, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- RTU-1-p3
  { src := 4, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- SW-B1-p7
  { src := 5, dst := 8, base := 0, entries := [⟨0, 18450, 0⟩, ⟨18450, 40530, 128⟩, ⟨40530, 41600, 0⟩, ⟨41600, 59200, 128⟩, ⟨59200, 1895090, 127⟩, ⟨1895090, 2000000, 0⟩] },
  -- SW-B1-p6
  { src := 5, dst := 10, base := 0, entries := [⟨0, 5810, 0⟩, ⟨5810, 76210, 128⟩, ⟨76210, 882450, 127⟩, ⟨882450, 1005810, 0⟩, ⟨1005810, 1058610, 128⟩, ⟨1058610, 1882450, 127⟩, ⟨1882450, 2000000, 0⟩] },
  -- SW-B1-p3
  { src := 5, dst := 6, base := 0, entries := [⟨0, 6664, 127⟩, ⟨6664, 19000, 0⟩, ⟨19000, 20440, 128⟩, ⟨20440, 24000, 0⟩, ⟨24000, 25760, 128⟩, ⟨25760, 256664, 127⟩, ⟨256664, 269000, 0⟩, ⟨269000, 270440, 128⟩, ⟨270440, 506664, 127⟩, ⟨506664, 519000, 0⟩, ⟨519000, 520440, 128⟩, ⟨520440, 756664, 127⟩, ⟨756664, 769000, 0⟩, ⟨769000, 770440, 128⟩, ⟨770440, 1006664, 127⟩, ⟨1006664, 1019000, 0⟩, ⟨1019000, 1020440, 128⟩, ⟨1020440, 1024000, 0⟩, ⟨1024000, 1025760, 128⟩, ⟨1025760, 1256664, 127⟩, ⟨1256664, 1269000, 0⟩, ⟨1269000, 1270440, 128⟩, ⟨1270440, 1506664, 127⟩, ⟨1506664, 1519000, 0⟩, ⟨1519000, 1520440, 128⟩, ⟨1520440, 1756664, 127⟩, ⟨1756664, 1769000, 0⟩, ⟨1769000, 1770440, 128⟩, ⟨1770440, 2000000, 127⟩] },
  -- SW-B1-p1
  { src := 5, dst := 7, base := 0, entries := [⟨0, 21064, 127⟩, ⟨21064, 33400, 0⟩, ⟨33400, 34840, 128⟩, ⟨34840, 271064, 127⟩, ⟨271064, 283400, 0⟩, ⟨283400, 284840, 128⟩, ⟨284840, 521064, 127⟩, ⟨521064, 533400, 0⟩, ⟨533400, 534840, 128⟩, ⟨534840, 771064, 127⟩, ⟨771064, 783400, 0⟩, ⟨783400, 784840, 128⟩, ⟨784840, 1021064, 127⟩, ⟨1021064, 1033400, 0⟩, ⟨1033400, 1034840, 128⟩, ⟨1034840, 1271064, 127⟩, ⟨1271064, 1283400, 0⟩, ⟨1283400, 1284840, 128⟩, ⟨1284840, 1521064, 127⟩, ⟨1521064, 1533400, 0⟩, ⟨1533400, 1534840, 128⟩, ⟨1534840, 1771064, 127⟩, ⟨1771064, 1783400, 0⟩, ⟨1783400, 1784840, 128⟩, ⟨1784840, 2000000, 127⟩] },
  -- SW-B1-p9
  { src := 5, dst := 11, base := 0, entries := [⟨0, 71940, 0⟩, ⟨71940, 86340, 128⟩, ⟨86340, 198580, 127⟩, ⟨198580, 321940, 0⟩, ⟨321940, 336340, 128⟩, ⟨336340, 448580, 127⟩, ⟨448580, 571940, 0⟩, ⟨571940, 586340, 128⟩, ⟨586340, 698580, 127⟩, ⟨698580, 821940, 0⟩, ⟨821940, 836340, 128⟩, ⟨836340, 948580, 127⟩, ⟨948580, 1071940, 0⟩, ⟨1071940, 1086340, 128⟩, ⟨1086340, 1198580, 127⟩, ⟨1198580, 1321940, 0⟩, ⟨1321940, 1336340, 128⟩, ⟨1336340, 1448580, 127⟩, ⟨1448580, 1571940, 0⟩, ⟨1571940, 1586340, 128⟩, ⟨1586340, 1698580, 127⟩, ⟨1698580, 1821940, 0⟩, ⟨1821940, 1836340, 128⟩, ⟨1836340, 1948580, 127⟩, ⟨1948580, 2000000, 0⟩] },
  -- SW-B1-p5
  { src := 5, dst := 12, base := 0, entries := [⟨0, 1114, 127⟩, ⟨1114, 13450, 0⟩, ⟨13450, 15658, 128⟩, ⟨15658, 23614, 127⟩, ⟨23614, 35950, 0⟩, ⟨35950, 37710, 128⟩, ⟨37710, 1023614, 127⟩, ⟨1023614, 1035950, 0⟩, ⟨1035950, 1037710, 128⟩, ⟨1037710, 2000000, 127⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- SW-B1-p4
  { src := 5, dst := 0, base := 0, entries := [⟨0, 7570, 0⟩, ⟨7570, 9330, 128⟩, ⟨9330, 12630, 0⟩, ⟨12630, 14390, 128⟩, ⟨14390, 23030, 0⟩, ⟨23030, 47350, 128⟩, ⟨47350, 52540, 0⟩, ⟨52540, 53980, 128⟩, ⟨53980, 57540, 0⟩, ⟨57540, 58980, 128⟩, ⟨58980, 67540, 0⟩, ⟨67540, 71796, 128⟩, ⟨71796, 75268, 127⟩, ⟨75268, 87604, 0⟩, ⟨87604, 91860, 128⟩, ⟨91860, 101170, 0⟩, ⟨101170, 105426, 128⟩, ⟨105426, 108726, 0⟩, ⟨108726, 112982, 128⟩, ⟨112982, 290204, 127⟩, ⟨290204, 302540, 0⟩, ⟨302540, 303980, 128⟩, ⟨303980, 307540, 0⟩, ⟨307540, 308980, 128⟩, ⟨308980, 540204, 127⟩, ⟨540204, 552540, 0⟩, ⟨552540, 553980, 128⟩, ⟨553980, 557540, 0⟩, ⟨557540, 558980, 128⟩, ⟨558980, 790204, 127⟩, ⟨790204, 802540, 0⟩, ⟨802540, 803980, 128⟩, ⟨803980, 807540, 0⟩, ⟨807540, 808980, 128⟩, ⟨808980, 995234, 127⟩, ⟨995234, 1007570, 0⟩, ⟨1007570, 1009330, 128⟩, ⟨1009330, 1012630, 0⟩, ⟨1012630, 1014390, 128⟩, ⟨1014390, 1040204, 127⟩, ⟨1040204, 1052540, 0⟩, ⟨1052540, 1053980, 128⟩, ⟨1053980, 1057540, 0⟩, ⟨1057540, 1058980, 128⟩, ⟨1058980, 1290204, 127⟩, ⟨1290204, 1302540, 0⟩, ⟨1302540, 1303980, 128⟩, ⟨1303980, 1307540, 0⟩, ⟨1307540, 1308980, 128⟩, ⟨1308980, 1540204, 127⟩, ⟨1540204, 1552540, 0⟩, ⟨1552540, 1553980, 128⟩, ⟨1553980, 1557540, 0⟩, ⟨1557540, 1558980, 128⟩, ⟨1558980, 1790204, 127⟩, ⟨1790204, 1802540, 0⟩, ⟨1802540, 1803980, 128⟩, ⟨1803980, 1807540, 0⟩, ⟨1807540, 1808980, 128⟩, ⟨1808980, 1995234, 127⟩, ⟨1995234, 2000000, 0⟩] },
  -- SW-B2-p11
  { src := 12, dst := 15, base := 0, entries := [⟨0, 18958, 0⟩, ⟨18958, 41038, 128⟩, ⟨41038, 41600, 0⟩, ⟨41600, 59200, 128⟩, ⟨59200, 1895598, 127⟩, ⟨1895598, 2000000, 0⟩] },
  -- SW-B2-p6
  { src := 12, dst := 17, base := 0, entries := [⟨0, 5810, 0⟩, ⟨5810, 76210, 128⟩, ⟨76210, 882450, 127⟩, ⟨882450, 1005810, 0⟩, ⟨1005810, 1058610, 128⟩, ⟨1058610, 1882450, 127⟩, ⟨1882450, 2000000, 0⟩] },
  -- SW-B2-p3
  { src := 12, dst := 13, base := 0, entries := [⟨0, 6664, 127⟩, ⟨6664, 19000, 0⟩, ⟨19000, 20440, 128⟩, ⟨20440, 24000, 0⟩, ⟨24000, 25760, 128⟩, ⟨25760, 256664, 127⟩, ⟨256664, 269000, 0⟩, ⟨269000, 270440, 128⟩, ⟨270440, 506664, 127⟩, ⟨506664, 519000, 0⟩, ⟨519000, 520440, 128⟩, ⟨520440, 756664, 127⟩, ⟨756664, 769000, 0⟩, ⟨769000, 770440, 128⟩, ⟨770440, 1006664, 127⟩, ⟨1006664, 1019000, 0⟩, ⟨1019000, 1020440, 128⟩, ⟨1020440, 1024000, 0⟩, ⟨1024000, 1025760, 128⟩, ⟨1025760, 1256664, 127⟩, ⟨1256664, 1269000, 0⟩, ⟨1269000, 1270440, 128⟩, ⟨1270440, 1506664, 127⟩, ⟨1506664, 1519000, 0⟩, ⟨1519000, 1520440, 128⟩, ⟨1520440, 1756664, 127⟩, ⟨1756664, 1769000, 0⟩, ⟨1769000, 1770440, 128⟩, ⟨1770440, 2000000, 127⟩] },
  -- SW-B2-p1
  { src := 12, dst := 14, base := 0, entries := [⟨0, 21064, 127⟩, ⟨21064, 33400, 0⟩, ⟨33400, 34840, 128⟩, ⟨34840, 271064, 127⟩, ⟨271064, 283400, 0⟩, ⟨283400, 284840, 128⟩, ⟨284840, 521064, 127⟩, ⟨521064, 533400, 0⟩, ⟨533400, 534840, 128⟩, ⟨534840, 771064, 127⟩, ⟨771064, 783400, 0⟩, ⟨783400, 784840, 128⟩, ⟨784840, 1021064, 127⟩, ⟨1021064, 1033400, 0⟩, ⟨1033400, 1034840, 128⟩, ⟨1034840, 1271064, 127⟩, ⟨1271064, 1283400, 0⟩, ⟨1283400, 1284840, 128⟩, ⟨1284840, 1521064, 127⟩, ⟨1521064, 1533400, 0⟩, ⟨1533400, 1534840, 128⟩, ⟨1534840, 1771064, 127⟩, ⟨1771064, 1783400, 0⟩, ⟨1783400, 1784840, 128⟩, ⟨1784840, 2000000, 127⟩] },
  -- SW-B2-p9
  { src := 12, dst := 18, base := 0, entries := [⟨0, 62200, 0⟩, ⟨62200, 76600, 128⟩, ⟨76600, 188840, 127⟩, ⟨188840, 312200, 0⟩, ⟨312200, 326600, 128⟩, ⟨326600, 438840, 127⟩, ⟨438840, 562200, 0⟩, ⟨562200, 576600, 128⟩, ⟨576600, 688840, 127⟩, ⟨688840, 812200, 0⟩, ⟨812200, 826600, 128⟩, ⟨826600, 938840, 127⟩, ⟨938840, 1062200, 0⟩, ⟨1062200, 1076600, 128⟩, ⟨1076600, 1188840, 127⟩, ⟨1188840, 1312200, 0⟩, ⟨1312200, 1326600, 128⟩, ⟨1326600, 1438840, 127⟩, ⟨1438840, 1562200, 0⟩, ⟨1562200, 1576600, 128⟩, ⟨1576600, 1688840, 127⟩, ⟨1688840, 1812200, 0⟩, ⟨1812200, 1826600, 128⟩, ⟨1826600, 1938840, 127⟩, ⟨1938840, 2000000, 0⟩] },
  -- SW-B2-p7
  { src := 12, dst := 5, base := 0, entries := [⟨0, 7570, 0⟩, ⟨7570, 9330, 128⟩, ⟨9330, 19730, 0⟩, ⟨19730, 31890, 128⟩, ⟨31890, 35464, 127⟩, ⟨35464, 47800, 0⟩, ⟨47800, 49240, 128⟩, ⟨49240, 67712, 127⟩, ⟨67712, 80048, 0⟩, ⟨80048, 84304, 128⟩, ⟨84304, 88834, 127⟩, ⟨88834, 101170, 0⟩, ⟨101170, 105426, 128⟩, ⟨105426, 285464, 127⟩, ⟨285464, 297800, 0⟩, ⟨297800, 299240, 128⟩, ⟨299240, 535464, 127⟩, ⟨535464, 547800, 0⟩, ⟨547800, 549240, 128⟩, ⟨549240, 785464, 127⟩, ⟨785464, 797800, 0⟩, ⟨797800, 799240, 128⟩, ⟨799240, 995234, 127⟩, ⟨995234, 1007570, 0⟩, ⟨1007570, 1009330, 128⟩, ⟨1009330, 1035464, 127⟩, ⟨1035464, 1047800, 0⟩, ⟨1047800, 1049240, 128⟩, ⟨1049240, 1285464, 127⟩, ⟨1285464, 1297800, 0⟩, ⟨1297800, 1299240, 128⟩, ⟨1299240, 1535464, 127⟩, ⟨1535464, 1547800, 0⟩, ⟨1547800, 1549240, 128⟩, ⟨1549240, 1785464, 127⟩, ⟨1785464, 1797800, 0⟩, ⟨1797800, 1799240, 128⟩, ⟨1799240, 1995234, 127⟩, ⟨1995234, 2000000, 0⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- SW-B3-p11
  { src := 19, dst := 22, base := 0, entries := [⟨0, 16242, 0⟩, ⟨16242, 38322, 128⟩, ⟨38322, 41600, 0⟩, ⟨41600, 59200, 128⟩, ⟨59200, 1892882, 127⟩, ⟨1892882, 2000000, 0⟩] },
  -- SW-B3-p6
  { src := 19, dst := 24, base := 0, entries := [⟨0, 5810, 0⟩, ⟨5810, 41010, 128⟩, ⟨41010, 42770, 0⟩, ⟨42770, 77970, 128⟩, ⟨77970, 882450, 127⟩, ⟨882450, 1005810, 0⟩, ⟨1005810, 1041010, 128⟩, ⟨1041010, 1042770, 0⟩, ⟨1042770, 1060370, 128⟩, ⟨1060370, 1882450, 127⟩, ⟨1882450, 2000000, 0⟩] },
  -- SW-B3-p3
  { src := 19, dst := 20, base := 0, entries := [⟨0, 6664, 127⟩, ⟨6664, 19000, 0⟩, ⟨19000, 20440, 128⟩, ⟨20440, 24000, 0⟩, ⟨24000, 25760, 128⟩, ⟨25760, 256664, 127⟩, ⟨256664, 269000, 0⟩, ⟨269000, 270440, 128⟩, ⟨270440, 506664, 127⟩, ⟨506664, 519000, 0⟩, ⟨519000, 520440, 128⟩, ⟨520440, 756664, 127⟩, ⟨756664, 769000, 0⟩, ⟨769000, 770440, 128⟩, ⟨770440, 1006664, 127⟩, ⟨1006664, 1019000, 0⟩, ⟨1019000, 1020440, 128⟩, ⟨1020440, 1024000, 0⟩, ⟨1024000, 1025760, 128⟩, ⟨1025760, 1256664, 127⟩, ⟨1256664, 1269000, 0⟩, ⟨1269000, 1270440, 128⟩, ⟨1270440, 1506664, 127⟩, ⟨1506664, 1519000, 0⟩, ⟨1519000, 1520440, 128⟩, ⟨1520440, 1756664, 127⟩, ⟨1756664, 1769000, 0⟩, ⟨1769000, 1770440, 128⟩, ⟨1770440, 2000000, 127⟩] },
  -- SW-B3-p1
  { src := 19, dst := 21, base := 0, entries := [⟨0, 21064, 127⟩, ⟨21064, 33400, 0⟩, ⟨33400, 34840, 128⟩, ⟨34840, 271064, 127⟩, ⟨271064, 283400, 0⟩, ⟨283400, 284840, 128⟩, ⟨284840, 521064, 127⟩, ⟨521064, 533400, 0⟩, ⟨533400, 534840, 128⟩, ⟨534840, 771064, 127⟩, ⟨771064, 783400, 0⟩, ⟨783400, 784840, 128⟩, ⟨784840, 1021064, 127⟩, ⟨1021064, 1033400, 0⟩, ⟨1033400, 1034840, 128⟩, ⟨1034840, 1271064, 127⟩, ⟨1271064, 1283400, 0⟩, ⟨1283400, 1284840, 128⟩, ⟨1284840, 1521064, 127⟩, ⟨1521064, 1533400, 0⟩, ⟨1533400, 1534840, 128⟩, ⟨1534840, 1771064, 127⟩, ⟨1771064, 1783400, 0⟩, ⟨1783400, 1784840, 128⟩, ⟨1784840, 2000000, 127⟩] },
  -- SW-B3-p5
  { src := 19, dst := 25, base := 0, entries := [⟨0, 10218, 0⟩, ⟨10218, 22058, 128⟩, ⟨22058, 886858, 127⟩, ⟨886858, 1010218, 0⟩, ⟨1010218, 1022058, 128⟩, ⟨1022058, 1886858, 127⟩, ⟨1886858, 2000000, 0⟩] },
  -- SW-B3-p4
  { src := 19, dst := 0, base := 0, entries := [⟨0, 5294, 127⟩, ⟨5294, 17630, 0⟩, ⟨17630, 19390, 128⟩, ⟨19390, 50204, 127⟩, ⟨50204, 62540, 0⟩, ⟨62540, 63980, 128⟩, ⟨63980, 67540, 0⟩, ⟨67540, 81908, 128⟩, ⟨81908, 101390, 127⟩, ⟨101390, 113726, 0⟩, ⟨113726, 117982, 128⟩, ⟨117982, 300204, 127⟩, ⟨300204, 312540, 0⟩, ⟨312540, 313980, 128⟩, ⟨313980, 550204, 127⟩, ⟨550204, 562540, 0⟩, ⟨562540, 563980, 128⟩, ⟨563980, 800204, 127⟩, ⟨800204, 812540, 0⟩, ⟨812540, 813980, 128⟩, ⟨813980, 1005294, 127⟩, ⟨1005294, 1017630, 0⟩, ⟨1017630, 1019390, 128⟩, ⟨1019390, 1050204, 127⟩, ⟨1050204, 1062540, 0⟩, ⟨1062540, 1063980, 128⟩, ⟨1063980, 1067364, 127⟩, ⟨1067364, 1079700, 0⟩, ⟨1079700, 1081908, 128⟩, ⟨1081908, 1300204, 127⟩, ⟨1300204, 1312540, 0⟩, ⟨1312540, 1313980, 128⟩, ⟨1313980, 1550204, 127⟩, ⟨1550204, 1562540, 0⟩, ⟨1562540, 1563980, 128⟩, ⟨1563980, 1800204, 127⟩, ⟨1800204, 1812540, 0⟩, ⟨1812540, 1813980, 128⟩, ⟨1813980, 2000000, 127⟩] },
  -- SW-ST-p7
  { src := 0, dst := 1, base := 0, entries := [⟨0, 8356, 0⟩, ⟨8356, 12612, 128⟩, ⟨12612, 73322, 127⟩, ⟨73322, 85658, 0⟩, ⟨85658, 87866, 128⟩, ⟨87866, 96840, 127⟩, ⟨96840, 109176, 0⟩, ⟨109176, 113432, 128⟩, ⟨113432, 116732, 0⟩, ⟨116732, 120988, 128⟩, ⟨120988, 121732, 0⟩, ⟨121732, 125988, 128⟩, ⟨125988, 1073322, 127⟩, ⟨1073322, 1085658, 0⟩, ⟨1085658, 1087866, 128⟩, ⟨1087866, 1996020, 127⟩, ⟨1996020, 2000000, 0⟩] }
]
def ports4 : List AutoTSN.Port := [
  -- SW-ST-p4
  { src := 0, dst := 3, base := 0, entries := [⟨0, 744, 127⟩, ⟨744, 13080, 0⟩, ⟨13080, 14840, 128⟩, ⟨14840, 18140, 0⟩, ⟨18140, 19900, 128⟩, ⟨19900, 23140, 0⟩, ⟨23140, 24900, 128⟩, ⟨24900, 45394, 127⟩, ⟨45394, 57730, 0⟩, ⟨57730, 59170, 128⟩, ⟨59170, 62730, 0⟩, ⟨62730, 64170, 128⟩, ⟨64170, 67730, 0⟩, ⟨67730, 69170, 128⟩, ⟨69170, 295394, 127⟩, ⟨295394, 307730, 0⟩, ⟨307730, 309170, 128⟩, ⟨309170, 312730, 0⟩, ⟨312730, 314170, 128⟩, ⟨314170, 317730, 0⟩, ⟨317730, 319170, 128⟩, ⟨319170, 545394, 127⟩, ⟨545394, 557730, 0⟩, ⟨557730, 559170, 128⟩, ⟨559170, 562730, 0⟩, ⟨562730, 564170, 128⟩, ⟨564170, 567730, 0⟩, ⟨567730, 569170, 128⟩, ⟨569170, 795394, 127⟩, ⟨795394, 807730, 0⟩, ⟨807730, 809170, 128⟩, ⟨809170, 812730, 0⟩, ⟨812730, 814170, 128⟩, ⟨814170, 817730, 0⟩, ⟨817730, 819170, 128⟩, ⟨819170, 1000744, 127⟩, ⟨1000744, 1013080, 0⟩, ⟨1013080, 1014840, 128⟩, ⟨1014840, 1018140, 0⟩, ⟨1018140, 1019900, 128⟩, ⟨1019900, 1023140, 0⟩, ⟨1023140, 1024900, 128⟩, ⟨1024900, 1045394, 127⟩, ⟨1045394, 1057730, 0⟩, ⟨1057730, 1059170, 128⟩, ⟨1059170, 1062730, 0⟩, ⟨1062730, 1064170, 128⟩, ⟨1064170, 1067730, 0⟩, ⟨1067730, 1069170, 128⟩, ⟨1069170, 1295394, 127⟩, ⟨1295394, 1307730, 0⟩, ⟨1307730, 1309170, 128⟩, ⟨1309170, 1312730, 0⟩, ⟨1312730, 1314170, 128⟩, ⟨1314170, 1317730, 0⟩, ⟨1317730, 1319170, 128⟩, ⟨1319170, 1545394, 127⟩, ⟨1545394, 1557730, 0⟩, ⟨1557730, 1559170, 128⟩, ⟨1559170, 1562730, 0⟩, ⟨1562730, 1564170, 128⟩, ⟨1564170, 1567730, 0⟩, ⟨1567730, 1569170, 128⟩, ⟨1569170, 1795394, 127⟩, ⟨1795394, 1807730, 0⟩, ⟨1807730, 1809170, 128⟩, ⟨1809170, 1812730, 0⟩, ⟨1812730, 1814170, 128⟩, ⟨1814170, 1817730, 0⟩, ⟨1817730, 1819170, 128⟩, ⟨1819170, 2000000, 127⟩] },
  -- SW-ST-p5
  { src := 0, dst := 4, base := 0, entries := [⟨0, 8316, 127⟩, ⟨8316, 20652, 0⟩, ⟨20652, 28812, 128⟩, ⟨28812, 2000000, 127⟩] },
  -- SW-ST-p0
  { src := 0, dst := 2, base := 0, entries := [⟨0, 26604, 127⟩, ⟨26604, 38940, 0⟩, ⟨38940, 63260, 128⟩, ⟨63260, 75546, 0⟩, ⟨75546, 79802, 128⟩, ⟨79802, 83450, 0⟩, ⟨83450, 99866, 128⟩, ⟨99866, 2000000, 127⟩] },
  -- SW-ST-p2
  { src := 0, dst := 5, base := 0, entries := [⟨0, 7492, 0⟩, ⟨7492, 9700, 128⟩, ⟨9700, 12492, 0⟩, ⟨12492, 14700, 128⟩, ⟨14700, 18104, 127⟩, ⟨18104, 30440, 0⟩, ⟨30440, 32200, 128⟩, ⟨32200, 35500, 0⟩, ⟨35500, 37260, 128⟩, ⟨37260, 1018104, 127⟩, ⟨1018104, 1030440, 0⟩, ⟨1030440, 1032200, 128⟩, ⟨1032200, 1035500, 0⟩, ⟨1035500, 1037260, 128⟩, ⟨1037260, 1995156, 127⟩, ⟨1995156, 2000000, 0⟩] },
  -- SW-ST-p6
  { src := 0, dst := 19, base := 0, entries := [⟨0, 5284, 0⟩, ⟨5284, 6468, 128⟩, ⟨6468, 10284, 0⟩, ⟨10284, 12492, 128⟩, ⟨12492, 24924, 127⟩, ⟨24924, 37260, 0⟩, ⟨37260, 39020, 128⟩, ⟨39020, 992948, 127⟩, ⟨992948, 1005284, 0⟩, ⟨1005284, 1006468, 128⟩, ⟨1006468, 1024924, 127⟩, ⟨1024924, 1037260, 0⟩, ⟨1037260, 1039020, 128⟩, ⟨1039020, 1992948, 127⟩, ⟨1992948, 2000000, 0⟩] }
]
def ports : List AutoTSN.Port := ports0 ++ ports1 ++ ports2 ++ ports3 ++ ports4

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
