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
Network: Factory floor, eight lines
SHA-256 of the certificate inputs: 96e301078bb1520886d78bca4d970c3ba8254a05c760b2d8e57a52456ad1f080
Devices: 333, cables: 343, streams: 384, windows: 3340. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- L1-SW-0
  ⟨1000, 1000⟩, -- L1-PLC
  ⟨1000, 1000⟩, -- L1-SPLC
  ⟨1000, 1000⟩, -- L1-HMI
  ⟨1000, 1000⟩, -- L1-EDGE
  ⟨1000, 1000⟩, -- L1-SW-1
  ⟨1000, 1000⟩, -- L1-DRV-1A
  ⟨1000, 1000⟩, -- L1-IO-1
  ⟨1000, 1000⟩, -- L1-DRV-1B
  ⟨1000, 1000⟩, -- L1-SW-2
  ⟨1000, 1000⟩, -- L1-PLC-2
  ⟨1000, 1000⟩, -- L1-DRV-2
  ⟨1000, 1000⟩, -- L1-IO-2
  ⟨1000, 1000⟩, -- L1-SIO-2
  ⟨1000, 1000⟩, -- L1-SW-3
  ⟨1000, 1000⟩, -- L1-PLC-3
  ⟨1000, 1000⟩, -- L1-DRV-3
  ⟨1000, 1000⟩, -- L1-IO-3
  ⟨1000, 1000⟩, -- L1-SIO-3
  ⟨1000, 1000⟩, -- L1-SW-4
  ⟨1000, 1000⟩, -- L1-CAM-4
  ⟨1000, 1000⟩, -- L1-RC-4
  ⟨1000, 1000⟩, -- L1-IO-4
  ⟨1000, 1000⟩, -- L1-LC-4
  ⟨1000, 1000⟩, -- L1-SW-5
  ⟨1000, 1000⟩, -- L1-PLC-5
  ⟨1000, 1000⟩, -- L1-DRV-5
  ⟨1000, 1000⟩, -- L1-IO-5
  ⟨1000, 1000⟩, -- L1-SIO-5
  ⟨1000, 1000⟩, -- L1-SW-6
  ⟨1000, 1000⟩, -- L1-CAM-6
  ⟨1000, 1000⟩, -- L1-RC-6
  ⟨1000, 1000⟩, -- L1-IO-6
  ⟨1000, 1000⟩, -- L1-LC-6
  ⟨1000, 1000⟩, -- L1-SW-7
  ⟨1000, 1000⟩, -- L1-CAM-7
  ⟨1000, 1000⟩, -- L1-TST-7
  ⟨1000, 1000⟩, -- L1-IO-7
  ⟨1000, 1000⟩, -- L1-SW-8
  ⟨1000, 1000⟩, -- L1-DRV-8A
  ⟨1000, 1000⟩, -- L1-IO-8
  ⟨1000, 1000⟩, -- L1-DRV-8B
  ⟨1000, 1000⟩, -- L2-SW-0
  ⟨1000, 1000⟩, -- L2-PLC
  ⟨1000, 1000⟩, -- L2-SPLC
  ⟨1000, 1000⟩, -- L2-HMI
  ⟨1000, 1000⟩, -- L2-EDGE
  ⟨1000, 1000⟩, -- L2-SW-1
  ⟨1000, 1000⟩, -- L2-DRV-1A
  ⟨1000, 1000⟩, -- L2-IO-1
  ⟨1000, 1000⟩, -- L2-DRV-1B
  ⟨1000, 1000⟩, -- L2-SW-2
  ⟨1000, 1000⟩, -- L2-RC-2
  ⟨1000, 1000⟩, -- L2-WC-2
  ⟨1000, 1000⟩, -- L2-IO-2
  ⟨1000, 1000⟩, -- L2-SIO-2
  ⟨1000, 1000⟩, -- L2-SW-3
  ⟨1000, 1000⟩, -- L2-RC-3
  ⟨1000, 1000⟩, -- L2-WC-3
  ⟨1000, 1000⟩, -- L2-IO-3
  ⟨1000, 1000⟩, -- L2-SIO-3
  ⟨1000, 1000⟩, -- L2-SW-4
  ⟨1000, 1000⟩, -- L2-CAM-4
  ⟨1000, 1000⟩, -- L2-RC-4
  ⟨1000, 1000⟩, -- L2-IO-4
  ⟨1000, 1000⟩, -- L2-LC-4
  ⟨1000, 1000⟩, -- L2-SW-5
  ⟨1000, 1000⟩, -- L2-RC-5
  ⟨1000, 1000⟩, -- L2-WC-5
  ⟨1000, 1000⟩, -- L2-IO-5
  ⟨1000, 1000⟩, -- L2-SIO-5
  ⟨1000, 1000⟩, -- L2-SW-6
  ⟨1000, 1000⟩, -- L2-RC-6
  ⟨1000, 1000⟩, -- L2-WC-6
  ⟨1000, 1000⟩, -- L2-IO-6
  ⟨1000, 1000⟩, -- L2-SIO-6
  ⟨1000, 1000⟩, -- L2-SW-7
  ⟨1000, 1000⟩, -- L2-CAM-7
  ⟨1000, 1000⟩, -- L2-TST-7
  ⟨1000, 1000⟩, -- L2-IO-7
  ⟨1000, 1000⟩, -- L2-SW-8
  ⟨1000, 1000⟩, -- L2-DRV-8A
  ⟨1000, 1000⟩, -- L2-IO-8
  ⟨1000, 1000⟩, -- L2-DRV-8B
  ⟨1000, 1000⟩, -- L3-SW-0
  ⟨1000, 1000⟩, -- L3-PLC
  ⟨1000, 1000⟩, -- L3-SPLC
  ⟨1000, 1000⟩, -- L3-HMI
  ⟨1000, 1000⟩, -- L3-EDGE
  ⟨1000, 1000⟩, -- L3-SW-1
  ⟨1000, 1000⟩, -- L3-DRV-1A
  ⟨1000, 1000⟩, -- L3-IO-1
  ⟨1000, 1000⟩, -- L3-DRV-1B
  ⟨1000, 1000⟩, -- L3-SW-2
  ⟨1000, 1000⟩, -- L3-RC-2
  ⟨1000, 1000⟩, -- L3-TMP-2
  ⟨1000, 1000⟩, -- L3-IO-2
  ⟨1000, 1000⟩, -- L3-SW-3
  ⟨1000, 1000⟩, -- L3-RC-3
  ⟨1000, 1000⟩, -- L3-TMP-3
  ⟨1000, 1000⟩, -- L3-IO-3
  ⟨1000, 1000⟩, -- L3-SW-4
  ⟨1000, 1000⟩, -- L3-CAM-4
  ⟨1000, 1000⟩, -- L3-RC-4
  ⟨1000, 1000⟩, -- L3-IO-4
  ⟨1000, 1000⟩, -- L3-LC-4
  ⟨1000, 1000⟩, -- L3-SW-5
  ⟨1000, 1000⟩, -- L3-RC-5
  ⟨1000, 1000⟩, -- L3-TMP-5
  ⟨1000, 1000⟩, -- L3-IO-5
  ⟨1000, 1000⟩, -- L3-SW-6
  ⟨1000, 1000⟩, -- L3-CAM-6
  ⟨1000, 1000⟩, -- L3-TST-6
  ⟨1000, 1000⟩, -- L3-IO-6
  ⟨1000, 1000⟩, -- L3-SW-7
  ⟨1000, 1000⟩, -- L3-DRV-7A
  ⟨1000, 1000⟩, -- L3-IO-7
  ⟨1000, 1000⟩, -- L3-DRV-7B
  ⟨1000, 1000⟩, -- L3-SW-8
  ⟨1000, 1000⟩, -- L3-AGV-8
  ⟨1000, 1000⟩, -- L3-IO-8
  ⟨1000, 1000⟩, -- L3-CAM-8
  ⟨1000, 1000⟩, -- L4-SW-0
  ⟨1000, 1000⟩, -- L4-PLC
  ⟨1000, 1000⟩, -- L4-SPLC
  ⟨1000, 1000⟩, -- L4-HMI
  ⟨1000, 1000⟩, -- L4-EDGE
  ⟨1000, 1000⟩, -- L4-SW-1
  ⟨1000, 1000⟩, -- L4-AGV-1
  ⟨1000, 1000⟩, -- L4-IO-1
  ⟨1000, 1000⟩, -- L4-CAM-1
  ⟨1000, 1000⟩, -- L4-SW-2
  ⟨1000, 1000⟩, -- L4-CNC-2
  ⟨1000, 1000⟩, -- L4-DRV-2
  ⟨1000, 1000⟩, -- L4-IO-2
  ⟨1000, 1000⟩, -- L4-SW-3
  ⟨1000, 1000⟩, -- L4-CNC-3
  ⟨1000, 1000⟩, -- L4-DRV-3
  ⟨1000, 1000⟩, -- L4-IO-3
  ⟨1000, 1000⟩, -- L4-SW-4
  ⟨1000, 1000⟩, -- L4-CAM-4
  ⟨1000, 1000⟩, -- L4-RC-4
  ⟨1000, 1000⟩, -- L4-IO-4
  ⟨1000, 1000⟩, -- L4-LC-4
  ⟨1000, 1000⟩, -- L4-SW-5
  ⟨1000, 1000⟩, -- L4-CNC-5
  ⟨1000, 1000⟩, -- L4-DRV-5
  ⟨1000, 1000⟩, -- L4-IO-5
  ⟨1000, 1000⟩, -- L4-SW-6
  ⟨1000, 1000⟩, -- L4-DRV-6A
  ⟨1000, 1000⟩, -- L4-CAM-6
  ⟨1000, 1000⟩, -- L4-IO-6
  ⟨1000, 1000⟩, -- L4-DRV-6B
  ⟨1000, 1000⟩, -- L4-SW-7
  ⟨1000, 1000⟩, -- L4-CAM-7
  ⟨1000, 1000⟩, -- L4-TST-7
  ⟨1000, 1000⟩, -- L4-IO-7
  ⟨1000, 1000⟩, -- L4-SW-8
  ⟨1000, 1000⟩, -- L4-DRV-8A
  ⟨1000, 1000⟩, -- L4-IO-8
  ⟨1000, 1000⟩, -- L4-DRV-8B
  ⟨1000, 1000⟩, -- L5-SW-0
  ⟨1000, 1000⟩, -- L5-PLC
  ⟨1000, 1000⟩, -- L5-SPLC
  ⟨1000, 1000⟩, -- L5-HMI
  ⟨1000, 1000⟩, -- L5-EDGE
  ⟨1000, 1000⟩, -- L5-SW-1
  ⟨1000, 1000⟩, -- L5-DRV-1A
  ⟨1000, 1000⟩, -- L5-IO-1
  ⟨1000, 1000⟩, -- L5-DRV-1B
  ⟨1000, 1000⟩, -- L5-SW-2
  ⟨1000, 1000⟩, -- L5-CAM-2
  ⟨1000, 1000⟩, -- L5-RC-2
  ⟨1000, 1000⟩, -- L5-IO-2
  ⟨1000, 1000⟩, -- L5-LC-2
  ⟨1000, 1000⟩, -- L5-SW-3
  ⟨1000, 1000⟩, -- L5-DRV-3A
  ⟨1000, 1000⟩, -- L5-CAM-3
  ⟨1000, 1000⟩, -- L5-IO-3
  ⟨1000, 1000⟩, -- L5-DRV-3B
  ⟨1000, 1000⟩, -- L5-SW-4
  ⟨1000, 1000⟩, -- L5-CAM-4
  ⟨1000, 1000⟩, -- L5-TST-4
  ⟨1000, 1000⟩, -- L5-IO-4
  ⟨1000, 1000⟩, -- L5-SW-5
  ⟨1000, 1000⟩, -- L5-CAM-5
  ⟨1000, 1000⟩, -- L5-RC-5
  ⟨1000, 1000⟩, -- L5-IO-5
  ⟨1000, 1000⟩, -- L5-LC-5
  ⟨1000, 1000⟩, -- L5-SW-6
  ⟨1000, 1000⟩, -- L5-RC-6
  ⟨1000, 1000⟩, -- L5-WC-6
  ⟨1000, 1000⟩, -- L5-IO-6
  ⟨1000, 1000⟩, -- L5-SIO-6
  ⟨1000, 1000⟩, -- L5-SW-7
  ⟨1000, 1000⟩, -- L5-CAM-7
  ⟨1000, 1000⟩, -- L5-TST-7
  ⟨1000, 1000⟩, -- L5-IO-7
  ⟨1000, 1000⟩, -- L5-SW-8
  ⟨1000, 1000⟩, -- L5-DRV-8A
  ⟨1000, 1000⟩, -- L5-IO-8
  ⟨1000, 1000⟩, -- L5-DRV-8B
  ⟨1000, 1000⟩, -- L6-SW-0
  ⟨1000, 1000⟩, -- L6-PLC
  ⟨1000, 1000⟩, -- L6-SPLC
  ⟨1000, 1000⟩, -- L6-HMI
  ⟨1000, 1000⟩, -- L6-EDGE
  ⟨1000, 1000⟩, -- L6-SW-1
  ⟨1000, 1000⟩, -- L6-DRV-1A
  ⟨1000, 1000⟩, -- L6-IO-1
  ⟨1000, 1000⟩, -- L6-DRV-1B
  ⟨1000, 1000⟩, -- L6-SW-2
  ⟨1000, 1000⟩, -- L6-DRV-2A
  ⟨1000, 1000⟩, -- L6-CAM-2
  ⟨1000, 1000⟩, -- L6-IO-2
  ⟨1000, 1000⟩, -- L6-DRV-2B
  ⟨1000, 1000⟩, -- L6-SW-3
  ⟨1000, 1000⟩, -- L6-CAM-3
  ⟨1000, 1000⟩, -- L6-RC-3
  ⟨1000, 1000⟩, -- L6-IO-3
  ⟨1000, 1000⟩, -- L6-LC-3
  ⟨1000, 1000⟩, -- L6-SW-4
  ⟨1000, 1000⟩, -- L6-DRV-4A
  ⟨1000, 1000⟩, -- L6-CAM-4
  ⟨1000, 1000⟩, -- L6-IO-4
  ⟨1000, 1000⟩, -- L6-DRV-4B
  ⟨1000, 1000⟩, -- L6-SW-5
  ⟨1000, 1000⟩, -- L6-PLC-5
  ⟨1000, 1000⟩, -- L6-DRV-5
  ⟨1000, 1000⟩, -- L6-IO-5
  ⟨1000, 1000⟩, -- L6-SIO-5
  ⟨1000, 1000⟩, -- L6-SW-6
  ⟨1000, 1000⟩, -- L6-CAM-6
  ⟨1000, 1000⟩, -- L6-TST-6
  ⟨1000, 1000⟩, -- L6-IO-6
  ⟨1000, 1000⟩, -- L6-SW-7
  ⟨1000, 1000⟩, -- L6-CAM-7
  ⟨1000, 1000⟩, -- L6-RC-7
  ⟨1000, 1000⟩, -- L6-IO-7
  ⟨1000, 1000⟩, -- L6-LC-7
  ⟨1000, 1000⟩, -- L6-SW-8
  ⟨1000, 1000⟩, -- L6-DRV-8A
  ⟨1000, 1000⟩, -- L6-IO-8
  ⟨1000, 1000⟩, -- L6-DRV-8B
  ⟨1000, 1000⟩, -- L7-SW-0
  ⟨1000, 1000⟩, -- L7-PLC
  ⟨1000, 1000⟩, -- L7-SPLC
  ⟨1000, 1000⟩, -- L7-HMI
  ⟨1000, 1000⟩, -- L7-EDGE
  ⟨1000, 1000⟩, -- L7-SW-1
  ⟨1000, 1000⟩, -- L7-AGV-1
  ⟨1000, 1000⟩, -- L7-IO-1
  ⟨1000, 1000⟩, -- L7-CAM-1
  ⟨1000, 1000⟩, -- L7-SW-2
  ⟨1000, 1000⟩, -- L7-CAM-2
  ⟨1000, 1000⟩, -- L7-RC-2
  ⟨1000, 1000⟩, -- L7-IO-2
  ⟨1000, 1000⟩, -- L7-LC-2
  ⟨1000, 1000⟩, -- L7-SW-3
  ⟨1000, 1000⟩, -- L7-LBL-3
  ⟨1000, 1000⟩, -- L7-CAM-3
  ⟨1000, 1000⟩, -- L7-IO-3
  ⟨1000, 1000⟩, -- L7-SW-4
  ⟨1000, 1000⟩, -- L7-DRV-4A
  ⟨1000, 1000⟩, -- L7-CAM-4
  ⟨1000, 1000⟩, -- L7-IO-4
  ⟨1000, 1000⟩, -- L7-DRV-4B
  ⟨1000, 1000⟩, -- L7-SW-5
  ⟨1000, 1000⟩, -- L7-CAM-5
  ⟨1000, 1000⟩, -- L7-TST-5
  ⟨1000, 1000⟩, -- L7-IO-5
  ⟨1000, 1000⟩, -- L7-SW-6
  ⟨1000, 1000⟩, -- L7-CAM-6
  ⟨1000, 1000⟩, -- L7-TST-6
  ⟨1000, 1000⟩, -- L7-IO-6
  ⟨1000, 1000⟩, -- L7-SW-7
  ⟨1000, 1000⟩, -- L7-CAM-7
  ⟨1000, 1000⟩, -- L7-RC-7
  ⟨1000, 1000⟩, -- L7-IO-7
  ⟨1000, 1000⟩, -- L7-LC-7
  ⟨1000, 1000⟩, -- L7-SW-8
  ⟨1000, 1000⟩, -- L7-DRV-8A
  ⟨1000, 1000⟩, -- L7-IO-8
  ⟨1000, 1000⟩, -- L7-DRV-8B
  ⟨1000, 1000⟩, -- L8-SW-0
  ⟨1000, 1000⟩, -- L8-PLC
  ⟨1000, 1000⟩, -- L8-SPLC
  ⟨1000, 1000⟩, -- L8-HMI
  ⟨1000, 1000⟩, -- L8-EDGE
  ⟨1000, 1000⟩, -- L8-SW-1
  ⟨1000, 1000⟩, -- L8-DRV-1A
  ⟨1000, 1000⟩, -- L8-IO-1
  ⟨1000, 1000⟩, -- L8-DRV-1B
  ⟨1000, 1000⟩, -- L8-SW-2
  ⟨1000, 1000⟩, -- L8-CAM-2
  ⟨1000, 1000⟩, -- L8-RC-2
  ⟨1000, 1000⟩, -- L8-IO-2
  ⟨1000, 1000⟩, -- L8-LC-2
  ⟨1000, 1000⟩, -- L8-SW-3
  ⟨1000, 1000⟩, -- L8-LBL-3
  ⟨1000, 1000⟩, -- L8-CAM-3
  ⟨1000, 1000⟩, -- L8-IO-3
  ⟨1000, 1000⟩, -- L8-SW-4
  ⟨1000, 1000⟩, -- L8-DRV-4A
  ⟨1000, 1000⟩, -- L8-IO-4
  ⟨1000, 1000⟩, -- L8-DRV-4B
  ⟨1000, 1000⟩, -- L8-SW-5
  ⟨1000, 1000⟩, -- L8-CAM-5
  ⟨1000, 1000⟩, -- L8-RC-5
  ⟨1000, 1000⟩, -- L8-IO-5
  ⟨1000, 1000⟩, -- L8-LC-5
  ⟨1000, 1000⟩, -- L8-SW-6
  ⟨1000, 1000⟩, -- L8-LBL-6
  ⟨1000, 1000⟩, -- L8-CAM-6
  ⟨1000, 1000⟩, -- L8-IO-6
  ⟨1000, 1000⟩, -- L8-SW-7
  ⟨1000, 1000⟩, -- L8-AGV-7
  ⟨1000, 1000⟩, -- L8-IO-7
  ⟨1000, 1000⟩, -- L8-CAM-7
  ⟨1000, 1000⟩, -- L8-SW-8
  ⟨1000, 1000⟩, -- L8-DRV-8A
  ⟨1000, 1000⟩, -- L8-IO-8
  ⟨1000, 1000⟩, -- L8-DRV-8B
  ⟨1000, 1000⟩, -- DS-1A
  ⟨1000, 1000⟩, -- DS-1B
  ⟨1000, 1000⟩, -- DS-2A
  ⟨1000, 1000⟩, -- DS-2B
  ⟨1000, 1000⟩, -- DS-3A
  ⟨1000, 1000⟩, -- DS-3B
  ⟨1000, 1000⟩, -- DS-4A
  ⟨1000, 1000⟩, -- DS-4B
  ⟨1000, 1000⟩, -- MES
  ⟨1000, 1000⟩ -- SCADA
]

def links : List AutoTSN.Link := [
  ⟨1, 0, 1000, 15⟩,
  ⟨2, 0, 100, 15⟩,
  ⟨3, 0, 1000, 50⟩,
  ⟨4, 0, 1000, 15⟩,
  ⟨6, 5, 100, 40⟩,
  ⟨7, 5, 100, 40⟩,
  ⟨8, 5, 100, 40⟩,
  ⟨10, 9, 1000, 25⟩,
  ⟨11, 9, 100, 40⟩,
  ⟨12, 9, 100, 40⟩,
  ⟨13, 9, 100, 40⟩,
  ⟨15, 14, 1000, 25⟩,
  ⟨16, 14, 100, 40⟩,
  ⟨17, 14, 100, 40⟩,
  ⟨18, 14, 100, 40⟩,
  ⟨20, 19, 1000, 25⟩,
  ⟨21, 19, 1000, 25⟩,
  ⟨22, 19, 100, 40⟩,
  ⟨23, 19, 100, 40⟩,
  ⟨25, 24, 1000, 25⟩,
  ⟨26, 24, 100, 40⟩,
  ⟨27, 24, 100, 40⟩,
  ⟨28, 24, 100, 40⟩,
  ⟨30, 29, 1000, 25⟩,
  ⟨31, 29, 1000, 25⟩,
  ⟨32, 29, 100, 40⟩,
  ⟨33, 29, 100, 40⟩,
  ⟨35, 34, 1000, 25⟩,
  ⟨36, 34, 1000, 25⟩,
  ⟨37, 34, 100, 40⟩,
  ⟨39, 38, 100, 40⟩,
  ⟨40, 38, 100, 40⟩,
  ⟨41, 38, 100, 40⟩,
  ⟨0, 5, 1000, 150⟩,
  ⟨5, 9, 1000, 150⟩,
  ⟨9, 14, 1000, 150⟩,
  ⟨14, 19, 1000, 150⟩,
  ⟨19, 24, 1000, 75⟩,
  ⟨24, 29, 1000, 150⟩,
  ⟨29, 34, 1000, 150⟩,
  ⟨34, 38, 1000, 150⟩,
  ⟨38, 0, 1000, 150⟩,
  ⟨43, 42, 1000, 15⟩,
  ⟨44, 42, 100, 15⟩,
  ⟨45, 42, 1000, 50⟩,
  ⟨46, 42, 1000, 15⟩,
  ⟨48, 47, 100, 40⟩,
  ⟨49, 47, 100, 40⟩,
  ⟨50, 47, 100, 40⟩,
  ⟨52, 51, 1000, 25⟩,
  ⟨53, 51, 1000, 25⟩,
  ⟨54, 51, 100, 40⟩,
  ⟨55, 51, 100, 40⟩,
  ⟨57, 56, 1000, 25⟩,
  ⟨58, 56, 1000, 25⟩,
  ⟨59, 56, 100, 40⟩,
  ⟨60, 56, 100, 40⟩,
  ⟨62, 61, 1000, 25⟩,
  ⟨63, 61, 1000, 25⟩,
  ⟨64, 61, 100, 40⟩,
  ⟨65, 61, 100, 40⟩,
  ⟨67, 66, 1000, 25⟩,
  ⟨68, 66, 1000, 25⟩,
  ⟨69, 66, 100, 40⟩,
  ⟨70, 66, 100, 40⟩,
  ⟨72, 71, 1000, 25⟩,
  ⟨73, 71, 1000, 25⟩,
  ⟨74, 71, 100, 40⟩,
  ⟨75, 71, 100, 40⟩,
  ⟨77, 76, 1000, 25⟩,
  ⟨78, 76, 1000, 25⟩,
  ⟨79, 76, 100, 40⟩,
  ⟨81, 80, 100, 40⟩,
  ⟨82, 80, 100, 40⟩,
  ⟨83, 80, 100, 40⟩,
  ⟨42, 47, 1000, 150⟩,
  ⟨47, 51, 1000, 150⟩,
  ⟨51, 56, 1000, 150⟩,
  ⟨56, 61, 1000, 150⟩,
  ⟨61, 66, 1000, 75⟩,
  ⟨66, 71, 1000, 150⟩,
  ⟨71, 76, 1000, 150⟩,
  ⟨76, 80, 1000, 150⟩,
  ⟨80, 42, 1000, 150⟩,
  ⟨85, 84, 1000, 15⟩,
  ⟨86, 84, 100, 15⟩,
  ⟨87, 84, 1000, 50⟩,
  ⟨88, 84, 1000, 15⟩,
  ⟨90, 89, 100, 40⟩,
  ⟨91, 89, 100, 40⟩,
  ⟨92, 89, 100, 40⟩,
  ⟨94, 93, 1000, 25⟩,
  ⟨95, 93, 100, 40⟩,
  ⟨96, 93, 100, 40⟩,
  ⟨98, 97, 1000, 25⟩,
  ⟨99, 97, 100, 40⟩,
  ⟨100, 97, 100, 40⟩,
  ⟨102, 101, 1000, 25⟩,
  ⟨103, 101, 1000, 25⟩,
  ⟨104, 101, 100, 40⟩,
  ⟨105, 101, 100, 40⟩,
  ⟨107, 106, 1000, 25⟩,
  ⟨108, 106, 100, 40⟩,
  ⟨109, 106, 100, 40⟩,
  ⟨111, 110, 1000, 25⟩,
  ⟨112, 110, 1000, 25⟩,
  ⟨113, 110, 100, 40⟩,
  ⟨115, 114, 100, 40⟩,
  ⟨116, 114, 100, 40⟩,
  ⟨117, 114, 100, 40⟩,
  ⟨119, 118, 1000, 25⟩,
  ⟨120, 118, 100, 40⟩,
  ⟨121, 118, 1000, 25⟩,
  ⟨84, 89, 1000, 150⟩,
  ⟨89, 93, 1000, 150⟩,
  ⟨93, 97, 1000, 150⟩,
  ⟨97, 101, 1000, 150⟩,
  ⟨101, 106, 1000, 75⟩,
  ⟨106, 110, 1000, 150⟩,
  ⟨110, 114, 1000, 150⟩,
  ⟨114, 118, 1000, 150⟩,
  ⟨118, 84, 1000, 150⟩,
  ⟨123, 122, 1000, 15⟩,
  ⟨124, 122, 100, 15⟩,
  ⟨125, 122, 1000, 50⟩,
  ⟨126, 122, 1000, 15⟩,
  ⟨128, 127, 1000, 25⟩,
  ⟨129, 127, 100, 40⟩,
  ⟨130, 127, 1000, 25⟩,
  ⟨132, 131, 1000, 25⟩,
  ⟨133, 131, 100, 40⟩,
  ⟨134, 131, 100, 40⟩,
  ⟨136, 135, 1000, 25⟩,
  ⟨137, 135, 100, 40⟩,
  ⟨138, 135, 100, 40⟩,
  ⟨140, 139, 1000, 25⟩,
  ⟨141, 139, 1000, 25⟩,
  ⟨142, 139, 100, 40⟩,
  ⟨143, 139, 100, 40⟩,
  ⟨145, 144, 1000, 25⟩,
  ⟨146, 144, 100, 40⟩,
  ⟨147, 144, 100, 40⟩,
  ⟨149, 148, 100, 40⟩,
  ⟨150, 148, 1000, 25⟩,
  ⟨151, 148, 100, 40⟩,
  ⟨152, 148, 100, 40⟩,
  ⟨154, 153, 1000, 25⟩,
  ⟨155, 153, 1000, 25⟩,
  ⟨156, 153, 100, 40⟩,
  ⟨158, 157, 100, 40⟩,
  ⟨159, 157, 100, 40⟩,
  ⟨160, 157, 100, 40⟩,
  ⟨122, 127, 1000, 150⟩,
  ⟨127, 131, 1000, 150⟩,
  ⟨131, 135, 1000, 150⟩,
  ⟨135, 139, 1000, 150⟩,
  ⟨139, 144, 1000, 75⟩,
  ⟨144, 148, 1000, 150⟩,
  ⟨148, 153, 1000, 150⟩,
  ⟨153, 157, 1000, 150⟩,
  ⟨157, 122, 1000, 150⟩,
  ⟨162, 161, 1000, 15⟩,
  ⟨163, 161, 100, 15⟩,
  ⟨164, 161, 1000, 50⟩,
  ⟨165, 161, 1000, 15⟩,
  ⟨167, 166, 100, 40⟩,
  ⟨168, 166, 100, 40⟩,
  ⟨169, 166, 100, 40⟩,
  ⟨171, 170, 1000, 25⟩,
  ⟨172, 170, 1000, 25⟩,
  ⟨173, 170, 100, 40⟩,
  ⟨174, 170, 100, 40⟩,
  ⟨176, 175, 100, 40⟩,
  ⟨177, 175, 1000, 25⟩,
  ⟨178, 175, 100, 40⟩,
  ⟨179, 175, 100, 40⟩,
  ⟨181, 180, 1000, 25⟩,
  ⟨182, 180, 1000, 25⟩,
  ⟨183, 180, 100, 40⟩,
  ⟨185, 184, 1000, 25⟩,
  ⟨186, 184, 1000, 25⟩,
  ⟨187, 184, 100, 40⟩,
  ⟨188, 184, 100, 40⟩,
  ⟨190, 189, 1000, 25⟩,
  ⟨191, 189, 1000, 25⟩,
  ⟨192, 189, 100, 40⟩,
  ⟨193, 189, 100, 40⟩,
  ⟨195, 194, 1000, 25⟩,
  ⟨196, 194, 1000, 25⟩,
  ⟨197, 194, 100, 40⟩,
  ⟨199, 198, 100, 40⟩,
  ⟨200, 198, 100, 40⟩,
  ⟨201, 198, 100, 40⟩,
  ⟨161, 166, 1000, 150⟩,
  ⟨166, 170, 1000, 150⟩,
  ⟨170, 175, 1000, 150⟩,
  ⟨175, 180, 1000, 150⟩,
  ⟨180, 184, 1000, 75⟩,
  ⟨184, 189, 1000, 150⟩,
  ⟨189, 194, 1000, 150⟩,
  ⟨194, 198, 1000, 150⟩,
  ⟨198, 161, 1000, 150⟩,
  ⟨203, 202, 1000, 15⟩,
  ⟨204, 202, 100, 15⟩,
  ⟨205, 202, 1000, 50⟩,
  ⟨206, 202, 1000, 15⟩,
  ⟨208, 207, 100, 40⟩,
  ⟨209, 207, 100, 40⟩,
  ⟨210, 207, 100, 40⟩,
  ⟨212, 211, 100, 40⟩,
  ⟨213, 211, 1000, 25⟩,
  ⟨214, 211, 100, 40⟩,
  ⟨215, 211, 100, 40⟩,
  ⟨217, 216, 1000, 25⟩,
  ⟨218, 216, 1000, 25⟩,
  ⟨219, 216, 100, 40⟩,
  ⟨220, 216, 100, 40⟩,
  ⟨222, 221, 100, 40⟩,
  ⟨223, 221, 1000, 25⟩,
  ⟨224, 221, 100, 40⟩,
  ⟨225, 221, 100, 40⟩,
  ⟨227, 226, 1000, 25⟩,
  ⟨228, 226, 100, 40⟩,
  ⟨229, 226, 100, 40⟩,
  ⟨230, 226, 100, 40⟩,
  ⟨232, 231, 1000, 25⟩,
  ⟨233, 231, 1000, 25⟩,
  ⟨234, 231, 100, 40⟩,
  ⟨236, 235, 1000, 25⟩,
  ⟨237, 235, 1000, 25⟩,
  ⟨238, 235, 100, 40⟩,
  ⟨239, 235, 100, 40⟩,
  ⟨241, 240, 100, 40⟩,
  ⟨242, 240, 100, 40⟩,
  ⟨243, 240, 100, 40⟩,
  ⟨202, 207, 1000, 150⟩,
  ⟨207, 211, 1000, 150⟩,
  ⟨211, 216, 1000, 150⟩,
  ⟨216, 221, 1000, 150⟩,
  ⟨221, 226, 1000, 75⟩,
  ⟨226, 231, 1000, 150⟩,
  ⟨231, 235, 1000, 150⟩,
  ⟨235, 240, 1000, 150⟩,
  ⟨240, 202, 1000, 150⟩,
  ⟨245, 244, 1000, 15⟩,
  ⟨246, 244, 100, 15⟩,
  ⟨247, 244, 1000, 50⟩,
  ⟨248, 244, 1000, 15⟩,
  ⟨250, 249, 1000, 25⟩,
  ⟨251, 249, 100, 40⟩,
  ⟨252, 249, 1000, 25⟩,
  ⟨254, 253, 1000, 25⟩,
  ⟨255, 253, 1000, 25⟩,
  ⟨256, 253, 100, 40⟩,
  ⟨257, 253, 100, 40⟩,
  ⟨259, 258, 1000, 25⟩,
  ⟨260, 258, 1000, 25⟩,
  ⟨261, 258, 100, 40⟩,
  ⟨263, 262, 100, 40⟩,
  ⟨264, 262, 1000, 25⟩,
  ⟨265, 262, 100, 40⟩,
  ⟨266, 262, 100, 40⟩,
  ⟨268, 267, 1000, 25⟩,
  ⟨269, 267, 1000, 25⟩,
  ⟨270, 267, 100, 40⟩,
  ⟨272, 271, 1000, 25⟩,
  ⟨273, 271, 1000, 25⟩,
  ⟨274, 271, 100, 40⟩,
  ⟨276, 275, 1000, 25⟩,
  ⟨277, 275, 1000, 25⟩,
  ⟨278, 275, 100, 40⟩,
  ⟨279, 275, 100, 40⟩,
  ⟨281, 280, 100, 40⟩,
  ⟨282, 280, 100, 40⟩,
  ⟨283, 280, 100, 40⟩,
  ⟨244, 249, 1000, 150⟩,
  ⟨249, 253, 1000, 150⟩,
  ⟨253, 258, 1000, 150⟩,
  ⟨258, 262, 1000, 150⟩,
  ⟨262, 267, 1000, 75⟩,
  ⟨267, 271, 1000, 150⟩,
  ⟨271, 275, 1000, 150⟩,
  ⟨275, 280, 1000, 150⟩,
  ⟨280, 244, 1000, 150⟩,
  ⟨285, 284, 1000, 15⟩,
  ⟨286, 284, 100, 15⟩,
  ⟨287, 284, 1000, 50⟩,
  ⟨288, 284, 1000, 15⟩,
  ⟨290, 289, 100, 40⟩,
  ⟨291, 289, 100, 40⟩,
  ⟨292, 289, 100, 40⟩,
  ⟨294, 293, 1000, 25⟩,
  ⟨295, 293, 1000, 25⟩,
  ⟨296, 293, 100, 40⟩,
  ⟨297, 293, 100, 40⟩,
  ⟨299, 298, 1000, 25⟩,
  ⟨300, 298, 1000, 25⟩,
  ⟨301, 298, 100, 40⟩,
  ⟨303, 302, 100, 40⟩,
  ⟨304, 302, 100, 40⟩,
  ⟨305, 302, 100, 40⟩,
  ⟨307, 306, 1000, 25⟩,
  ⟨308, 306, 1000, 25⟩,
  ⟨309, 306, 100, 40⟩,
  ⟨310, 306, 100, 40⟩,
  ⟨312, 311, 1000, 25⟩,
  ⟨313, 311, 1000, 25⟩,
  ⟨314, 311, 100, 40⟩,
  ⟨316, 315, 1000, 25⟩,
  ⟨317, 315, 100, 40⟩,
  ⟨318, 315, 1000, 25⟩,
  ⟨320, 319, 100, 40⟩,
  ⟨321, 319, 100, 40⟩,
  ⟨322, 319, 100, 40⟩,
  ⟨284, 289, 1000, 150⟩,
  ⟨289, 293, 1000, 150⟩,
  ⟨293, 298, 1000, 150⟩,
  ⟨298, 302, 1000, 150⟩,
  ⟨302, 306, 1000, 75⟩,
  ⟨306, 311, 1000, 150⟩,
  ⟨311, 315, 1000, 150⟩,
  ⟨315, 319, 1000, 150⟩,
  ⟨319, 284, 1000, 150⟩,
  ⟨0, 323, 10000, 150⟩,
  ⟨323, 324, 10000, 100⟩,
  ⟨324, 42, 10000, 150⟩,
  ⟨323, 325, 10000, 300⟩,
  ⟨324, 326, 10000, 300⟩,
  ⟨84, 325, 10000, 150⟩,
  ⟨325, 326, 10000, 100⟩,
  ⟨326, 122, 10000, 150⟩,
  ⟨325, 327, 10000, 300⟩,
  ⟨326, 328, 10000, 300⟩,
  ⟨161, 327, 10000, 150⟩,
  ⟨327, 328, 10000, 100⟩,
  ⟨328, 202, 10000, 150⟩,
  ⟨327, 329, 10000, 300⟩,
  ⟨328, 330, 10000, 300⟩,
  ⟨244, 329, 10000, 150⟩,
  ⟨329, 330, 10000, 100⟩,
  ⟨330, 284, 10000, 150⟩,
  ⟨331, 323, 10000, 50⟩,
  ⟨332, 324, 10000, 50⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 5, 6] },
  -- S2
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 5, 8] },
  -- S3
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [6, 5, 0, 1] },
  -- S4
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [8, 5, 0, 1] },
  -- S5
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [7, 5, 0, 1] },
  -- S6
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [10, 9, 11] },
  -- S7
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [11, 9, 10] },
  -- S8
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [12, 9, 10] },
  -- S9
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [13, 9, 5, 0, 2] },
  -- S10
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 5, 9, 11] },
  -- S11
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 5, 9, 10] },
  -- S12
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [10, 9, 5, 0, 1] },
  -- S13
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [15, 14, 16] },
  -- S14
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [16, 14, 15] },
  -- S15
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [17, 14, 15] },
  -- S16
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [18, 14, 9, 5, 0, 2] },
  -- S17
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 5, 9, 14, 16] },
  -- S18
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 5, 9, 14, 15] },
  -- S19
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [15, 14, 9, 5, 0, 1] },
  -- S20
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [1, 0, 5, 9, 14, 19, 21] },
  -- S21
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [21, 19, 14, 9, 5, 0, 1] },
  -- S22
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [20, 19, 21] },
  -- S23
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [23, 19, 14, 9, 5, 0, 2] },
  -- S24
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 5, 9, 14, 19, 21] },
  -- S25
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [22, 19, 14, 9, 5, 0, 1] },
  -- S26
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [25, 24, 26] },
  -- S27
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [26, 24, 25] },
  -- S28
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [27, 24, 25] },
  -- S29
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [28, 24, 29, 34, 38, 0, 2] },
  -- S30
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 38, 34, 29, 24, 26] },
  -- S31
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 38, 34, 29, 24, 25] },
  -- S32
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [25, 24, 29, 34, 38, 0, 1] },
  -- S33
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [1, 0, 38, 34, 29, 31] },
  -- S34
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [31, 29, 34, 38, 0, 1] },
  -- S35
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [30, 29, 31] },
  -- S36
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [33, 29, 34, 38, 0, 2] },
  -- S37
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 38, 34, 29, 31] },
  -- S38
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [32, 29, 34, 38, 0, 1] },
  -- S39
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [36, 34, 38, 0, 1] },
  -- S40
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [35, 34, 38, 0, 4] },
  -- S41
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [37, 34, 38, 0, 1] },
  -- S42
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 38, 39] },
  -- S43
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 38, 41] },
  -- S44
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [39, 38, 0, 1] },
  -- S45
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [41, 38, 0, 1] },
  -- S46
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [40, 38, 0, 1] },
  -- S47
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 3] },
  -- S48
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [3, 0, 1] },
  -- S49
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 4] },
  -- S50
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [4, 0, 1] },
  -- S51
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [43, 42, 47, 48] },
  -- S52
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [43, 42, 47, 50] },
  -- S53
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [48, 47, 42, 43] },
  -- S54
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [50, 47, 42, 43] },
  -- S55
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [49, 47, 42, 43] },
  -- S56
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [43, 42, 47, 51, 52] },
  -- S57
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [52, 51, 47, 42, 43] },
  -- S58
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [52, 51, 53] },
  -- S59
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [53, 51, 47, 42, 46] },
  -- S60
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [55, 51, 47, 42, 44] },
  -- S61
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [54, 51, 47, 42, 43] },
  -- S62
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [43, 42, 47, 51, 56, 57] },
  -- S63
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [57, 56, 51, 47, 42, 43] },
  -- S64
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [57, 56, 58] },
  -- S65
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [58, 56, 51, 47, 42, 46] },
  -- S66
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [60, 56, 51, 47, 42, 44] },
  -- S67
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [59, 56, 51, 47, 42, 43] },
  -- S68
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [43, 42, 47, 51, 56, 61, 63] },
  -- S69
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [63, 61, 56, 51, 47, 42, 43] },
  -- S70
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [62, 61, 63] },
  -- S71
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [65, 61, 56, 51, 47, 42, 44] },
  -- S72
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [44, 42, 47, 51, 56, 61, 63] },
  -- S73
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [64, 61, 56, 51, 47, 42, 43] },
  -- S74
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [43, 42, 80, 76, 71, 66, 67] },
  -- S75
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [67, 66, 71, 76, 80, 42, 43] },
  -- S76
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [67, 66, 68] },
  -- S77
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [68, 66, 71, 76, 80, 42, 46] },
  -- S78
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [70, 66, 71, 76, 80, 42, 44] },
  -- S79
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [69, 66, 71, 76, 80, 42, 43] },
  -- S80
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [43, 42, 80, 76, 71, 72] },
  -- S81
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [72, 71, 76, 80, 42, 43] },
  -- S82
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [72, 71, 73] },
  -- S83
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [73, 71, 76, 80, 42, 46] },
  -- S84
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [75, 71, 76, 80, 42, 44] },
  -- S85
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [74, 71, 76, 80, 42, 43] },
  -- S86
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [78, 76, 80, 42, 43] },
  -- S87
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [77, 76, 80, 42, 46] },
  -- S88
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [79, 76, 80, 42, 43] },
  -- S89
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [43, 42, 80, 81] },
  -- S90
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [43, 42, 80, 83] },
  -- S91
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [81, 80, 42, 43] },
  -- S92
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [83, 80, 42, 43] },
  -- S93
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [82, 80, 42, 43] },
  -- S94
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [43, 42, 45] },
  -- S95
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [45, 42, 43] },
  -- S96
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [43, 42, 46] },
  -- S97
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [46, 42, 43] },
  -- S98
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [85, 84, 89, 90] },
  -- S99
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [85, 84, 89, 92] },
  -- S100
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [90, 89, 84, 85] },
  -- S101
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [92, 89, 84, 85] },
  -- S102
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [91, 89, 84, 85] },
  -- S103
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [85, 84, 89, 93, 94] },
  -- S104
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [94, 93, 89, 84, 85] },
  -- S105
  { size := 64, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [95, 93, 89, 84, 85] },
  -- S106
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [96, 93, 89, 84, 85] },
  -- S107
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [85, 84, 89, 93, 97, 98] },
  -- S108
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [98, 97, 93, 89, 84, 85] },
  -- S109
  { size := 64, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [99, 97, 93, 89, 84, 85] },
  -- S110
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [100, 97, 93, 89, 84, 85] },
  -- S111
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [85, 84, 89, 93, 97, 101, 103] },
  -- S112
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [103, 101, 97, 93, 89, 84, 85] },
  -- S113
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [102, 101, 103] },
  -- S114
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [105, 101, 97, 93, 89, 84, 86] },
  -- S115
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [86, 84, 89, 93, 97, 101, 103] },
  -- S116
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [104, 101, 97, 93, 89, 84, 85] },
  -- S117
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [85, 84, 118, 114, 110, 106, 107] },
  -- S118
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [107, 106, 110, 114, 118, 84, 85] },
  -- S119
  { size := 64, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [108, 106, 110, 114, 118, 84, 85] },
  -- S120
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [109, 106, 110, 114, 118, 84, 85] },
  -- S121
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [112, 110, 114, 118, 84, 85] },
  -- S122
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [111, 110, 114, 118, 84, 88] },
  -- S123
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [113, 110, 114, 118, 84, 85] },
  -- S124
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [85, 84, 118, 114, 115] },
  -- S125
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [85, 84, 118, 114, 117] },
  -- S126
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [115, 114, 118, 84, 85] },
  -- S127
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [117, 114, 118, 84, 85] },
  -- S128
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [116, 114, 118, 84, 85] },
  -- S129
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [119, 118, 84, 85] },
  -- S130
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [85, 84, 118, 119] },
  -- S131
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [121, 118, 84, 85] },
  -- S132
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [120, 118, 84, 85] },
  -- S133
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [85, 84, 87] },
  -- S134
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [87, 84, 85] },
  -- S135
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [85, 84, 88] },
  -- S136
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [88, 84, 85] },
  -- S137
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [128, 127, 122, 123] },
  -- S138
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [123, 122, 127, 128] },
  -- S139
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [130, 127, 122, 123] },
  -- S140
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [129, 127, 122, 123] },
  -- S141
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [132, 131, 133] },
  -- S142
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [133, 131, 132] },
  -- S143
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [123, 122, 127, 131, 132] },
  -- S144
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [132, 131, 127, 122, 123] },
  -- S145
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [134, 131, 127, 122, 123] },
  -- S146
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [136, 135, 137] },
  -- S147
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [137, 135, 136] },
  -- S148
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [123, 122, 127, 131, 135, 136] },
  -- S149
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [136, 135, 131, 127, 122, 123] },
  -- S150
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [138, 135, 131, 127, 122, 123] },
  -- S151
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [123, 122, 127, 131, 135, 139, 141] },
  -- S152
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [141, 139, 135, 131, 127, 122, 123] },
  -- S153
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [140, 139, 141] },
  -- S154
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [143, 139, 135, 131, 127, 122, 124] },
  -- S155
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [124, 122, 127, 131, 135, 139, 141] },
  -- S156
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [142, 139, 135, 131, 127, 122, 123] },
  -- S157
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [145, 144, 146] },
  -- S158
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [146, 144, 145] },
  -- S159
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [123, 122, 157, 153, 148, 144, 145] },
  -- S160
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [145, 144, 148, 153, 157, 122, 123] },
  -- S161
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [147, 144, 148, 153, 157, 122, 123] },
  -- S162
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [123, 122, 157, 153, 148, 149] },
  -- S163
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [123, 122, 157, 153, 148, 152] },
  -- S164
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [149, 148, 153, 157, 122, 123] },
  -- S165
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [152, 148, 153, 157, 122, 123] },
  -- S166
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [150, 148, 153, 157, 122, 126] },
  -- S167
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [151, 148, 153, 157, 122, 123] },
  -- S168
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [155, 153, 157, 122, 123] },
  -- S169
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [154, 153, 157, 122, 126] },
  -- S170
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [156, 153, 157, 122, 123] },
  -- S171
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [123, 122, 157, 158] },
  -- S172
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [123, 122, 157, 160] },
  -- S173
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [158, 157, 122, 123] },
  -- S174
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [160, 157, 122, 123] },
  -- S175
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [159, 157, 122, 123] },
  -- S176
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [123, 122, 125] },
  -- S177
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [125, 122, 123] },
  -- S178
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [123, 122, 126] },
  -- S179
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [126, 122, 123] },
  -- S180
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [162, 161, 166, 167] },
  -- S181
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [162, 161, 166, 169] },
  -- S182
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [167, 166, 161, 162] },
  -- S183
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [169, 166, 161, 162] },
  -- S184
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [168, 166, 161, 162] },
  -- S185
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [162, 161, 166, 170, 172] },
  -- S186
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [172, 170, 166, 161, 162] },
  -- S187
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [171, 170, 172] },
  -- S188
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [174, 170, 166, 161, 163] },
  -- S189
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [163, 161, 166, 170, 172] },
  -- S190
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [173, 170, 166, 161, 162] },
  -- S191
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [162, 161, 166, 170, 175, 176] },
  -- S192
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [162, 161, 166, 170, 175, 179] },
  -- S193
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [176, 175, 170, 166, 161, 162] },
  -- S194
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [179, 175, 170, 166, 161, 162] },
  -- S195
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [177, 175, 170, 166, 161, 165] },
  -- S196
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [178, 175, 170, 166, 161, 162] },
  -- S197
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [182, 180, 175, 170, 166, 161, 162] },
  -- S198
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [181, 180, 175, 170, 166, 161, 165] },
  -- S199
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [183, 180, 175, 170, 166, 161, 162] },
  -- S200
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [162, 161, 198, 194, 189, 184, 186] },
  -- S201
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [186, 184, 189, 194, 198, 161, 162] },
  -- S202
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [185, 184, 186] },
  -- S203
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [188, 184, 189, 194, 198, 161, 163] },
  -- S204
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [163, 161, 198, 194, 189, 184, 186] },
  -- S205
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [187, 184, 189, 194, 198, 161, 162] },
  -- S206
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [162, 161, 198, 194, 189, 190] },
  -- S207
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [190, 189, 194, 198, 161, 162] },
  -- S208
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [190, 189, 191] },
  -- S209
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [191, 189, 194, 198, 161, 165] },
  -- S210
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [193, 189, 194, 198, 161, 163] },
  -- S211
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [192, 189, 194, 198, 161, 162] },
  -- S212
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [196, 194, 198, 161, 162] },
  -- S213
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [195, 194, 198, 161, 165] },
  -- S214
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [197, 194, 198, 161, 162] },
  -- S215
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [162, 161, 198, 199] },
  -- S216
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [162, 161, 198, 201] },
  -- S217
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [199, 198, 161, 162] },
  -- S218
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [201, 198, 161, 162] },
  -- S219
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [200, 198, 161, 162] },
  -- S220
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [162, 161, 164] },
  -- S221
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [164, 161, 162] },
  -- S222
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [162, 161, 165] },
  -- S223
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [165, 161, 162] },
  -- S224
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [203, 202, 207, 208] },
  -- S225
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [203, 202, 207, 210] },
  -- S226
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [208, 207, 202, 203] },
  -- S227
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [210, 207, 202, 203] },
  -- S228
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [209, 207, 202, 203] },
  -- S229
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [203, 202, 207, 211, 212] },
  -- S230
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [203, 202, 207, 211, 215] },
  -- S231
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [212, 211, 207, 202, 203] },
  -- S232
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [215, 211, 207, 202, 203] },
  -- S233
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [213, 211, 207, 202, 206] },
  -- S234
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [214, 211, 207, 202, 203] },
  -- S235
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [203, 202, 207, 211, 216, 218] },
  -- S236
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [218, 216, 211, 207, 202, 203] },
  -- S237
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [217, 216, 218] },
  -- S238
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [220, 216, 211, 207, 202, 204] },
  -- S239
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [204, 202, 207, 211, 216, 218] },
  -- S240
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [219, 216, 211, 207, 202, 203] },
  -- S241
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [203, 202, 207, 211, 216, 221, 222] },
  -- S242
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [203, 202, 207, 211, 216, 221, 225] },
  -- S243
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [222, 221, 216, 211, 207, 202, 203] },
  -- S244
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [225, 221, 216, 211, 207, 202, 203] },
  -- S245
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [223, 221, 216, 211, 207, 202, 206] },
  -- S246
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [224, 221, 216, 211, 207, 202, 203] },
  -- S247
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [227, 226, 228] },
  -- S248
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [228, 226, 227] },
  -- S249
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [229, 226, 227] },
  -- S250
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [230, 226, 231, 235, 240, 202, 204] },
  -- S251
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [204, 202, 240, 235, 231, 226, 228] },
  -- S252
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [203, 202, 240, 235, 231, 226, 227] },
  -- S253
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [227, 226, 231, 235, 240, 202, 203] },
  -- S254
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [233, 231, 235, 240, 202, 203] },
  -- S255
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [232, 231, 235, 240, 202, 206] },
  -- S256
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [234, 231, 235, 240, 202, 203] },
  -- S257
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [203, 202, 240, 235, 237] },
  -- S258
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [237, 235, 240, 202, 203] },
  -- S259
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [236, 235, 237] },
  -- S260
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [239, 235, 240, 202, 204] },
  -- S261
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [204, 202, 240, 235, 237] },
  -- S262
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [238, 235, 240, 202, 203] },
  -- S263
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [203, 202, 240, 241] },
  -- S264
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [203, 202, 240, 243] },
  -- S265
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [241, 240, 202, 203] },
  -- S266
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [243, 240, 202, 203] },
  -- S267
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [242, 240, 202, 203] },
  -- S268
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [203, 202, 205] },
  -- S269
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [205, 202, 203] },
  -- S270
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [203, 202, 206] },
  -- S271
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [206, 202, 203] },
  -- S272
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [250, 249, 244, 245] },
  -- S273
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [245, 244, 249, 250] },
  -- S274
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [252, 249, 244, 245] },
  -- S275
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [251, 249, 244, 245] },
  -- S276
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [245, 244, 249, 253, 255] },
  -- S277
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [255, 253, 249, 244, 245] },
  -- S278
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [254, 253, 255] },
  -- S279
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [257, 253, 249, 244, 246] },
  -- S280
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [246, 244, 249, 253, 255] },
  -- S281
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [256, 253, 249, 244, 245] },
  -- S282
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [245, 244, 249, 253, 258, 259] },
  -- S283
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [260, 258, 253, 249, 244, 245] },
  -- S284
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [261, 258, 253, 249, 244, 245] },
  -- S285
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [245, 244, 249, 253, 258, 262, 263] },
  -- S286
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [245, 244, 249, 253, 258, 262, 266] },
  -- S287
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [263, 262, 258, 253, 249, 244, 245] },
  -- S288
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [266, 262, 258, 253, 249, 244, 245] },
  -- S289
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [264, 262, 258, 253, 249, 244, 248] },
  -- S290
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [265, 262, 258, 253, 249, 244, 245] },
  -- S291
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [269, 267, 271, 275, 280, 244, 245] },
  -- S292
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [268, 267, 271, 275, 280, 244, 248] },
  -- S293
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [270, 267, 271, 275, 280, 244, 245] },
  -- S294
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [273, 271, 275, 280, 244, 245] },
  -- S295
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [272, 271, 275, 280, 244, 248] },
  -- S296
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [274, 271, 275, 280, 244, 245] },
  -- S297
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [245, 244, 280, 275, 277] },
  -- S298
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [277, 275, 280, 244, 245] },
  -- S299
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [276, 275, 277] },
  -- S300
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [279, 275, 280, 244, 246] },
  -- S301
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [246, 244, 280, 275, 277] },
  -- S302
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [278, 275, 280, 244, 245] },
  -- S303
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [245, 244, 280, 281] },
  -- S304
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [245, 244, 280, 283] },
  -- S305
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [281, 280, 244, 245] },
  -- S306
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [283, 280, 244, 245] },
  -- S307
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [282, 280, 244, 245] },
  -- S308
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [245, 244, 247] },
  -- S309
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [247, 244, 245] },
  -- S310
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [245, 244, 248] },
  -- S311
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [248, 244, 245] },
  -- S312
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 289, 290] },
  -- S313
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 289, 292] },
  -- S314
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [290, 289, 284, 285] },
  -- S315
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [292, 289, 284, 285] },
  -- S316
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [291, 289, 284, 285] },
  -- S317
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [285, 284, 289, 293, 295] },
  -- S318
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [295, 293, 289, 284, 285] },
  -- S319
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [294, 293, 295] },
  -- S320
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [297, 293, 289, 284, 286] },
  -- S321
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [286, 284, 289, 293, 295] },
  -- S322
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [296, 293, 289, 284, 285] },
  -- S323
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [285, 284, 289, 293, 298, 299] },
  -- S324
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [300, 298, 293, 289, 284, 285] },
  -- S325
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [301, 298, 293, 289, 284, 285] },
  -- S326
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 289, 293, 298, 302, 303] },
  -- S327
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 289, 293, 298, 302, 305] },
  -- S328
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [303, 302, 298, 293, 289, 284, 285] },
  -- S329
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [305, 302, 298, 293, 289, 284, 285] },
  -- S330
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [304, 302, 298, 293, 289, 284, 285] },
  -- S331
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [285, 284, 319, 315, 311, 306, 308] },
  -- S332
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [308, 306, 311, 315, 319, 284, 285] },
  -- S333
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [307, 306, 308] },
  -- S334
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [310, 306, 311, 315, 319, 284, 286] },
  -- S335
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [286, 284, 319, 315, 311, 306, 308] },
  -- S336
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [309, 306, 311, 315, 319, 284, 285] },
  -- S337
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [285, 284, 319, 315, 311, 312] },
  -- S338
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [313, 311, 315, 319, 284, 285] },
  -- S339
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [314, 311, 315, 319, 284, 285] },
  -- S340
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [316, 315, 319, 284, 285] },
  -- S341
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [285, 284, 319, 315, 316] },
  -- S342
  { size := 256, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [318, 315, 319, 284, 285] },
  -- S343
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [317, 315, 319, 284, 285] },
  -- S344
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 319, 320] },
  -- S345
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [285, 284, 319, 322] },
  -- S346
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [320, 319, 284, 285] },
  -- S347
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [322, 319, 284, 285] },
  -- S348
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [321, 319, 284, 285] },
  -- S349
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [285, 284, 287] },
  -- S350
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [287, 284, 285] },
  -- S351
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [285, 284, 288] },
  -- S352
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [288, 284, 285] },
  -- S353
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 323, 331] },
  -- S354
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 0, 1] },
  -- S355
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [4, 0, 323, 324, 332] },
  -- S356
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 323, 324, 42, 43] },
  -- S357
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [43, 42, 324, 323, 331] },
  -- S358
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 324, 42, 43] },
  -- S359
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [46, 42, 324, 332] },
  -- S360
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [43, 42, 324, 323, 0, 1] },
  -- S361
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [85, 84, 325, 323, 331] },
  -- S362
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 325, 84, 85] },
  -- S363
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [88, 84, 325, 323, 324, 332] },
  -- S364
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [85, 84, 325, 326, 122, 123] },
  -- S365
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [123, 122, 326, 324, 323, 331] },
  -- S366
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 324, 326, 122, 123] },
  -- S367
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [126, 122, 326, 324, 332] },
  -- S368
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [123, 122, 326, 325, 84, 85] },
  -- S369
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [162, 161, 327, 325, 323, 331] },
  -- S370
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 325, 327, 161, 162] },
  -- S371
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [165, 161, 327, 325, 323, 324, 332] },
  -- S372
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [162, 161, 327, 328, 202, 203] },
  -- S373
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [203, 202, 328, 326, 324, 323, 331] },
  -- S374
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 324, 326, 328, 202, 203] },
  -- S375
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [206, 202, 328, 326, 324, 332] },
  -- S376
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [203, 202, 328, 327, 161, 162] },
  -- S377
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [245, 244, 329, 327, 325, 323, 331] },
  -- S378
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 325, 327, 329, 244, 245] },
  -- S379
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [248, 244, 329, 327, 325, 323, 324, 332] },
  -- S380
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [245, 244, 329, 330, 284, 285] },
  -- S381
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [285, 284, 330, 328, 326, 324, 323, 331] },
  -- S382
  { size := 256, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [331, 323, 324, 326, 328, 330, 284, 285] },
  -- S383
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [288, 284, 330, 328, 326, 324, 332] },
  -- S384
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [285, 284, 330, 329, 244, 245] }
]

def windows0 : List AutoTSN.Window := [
  ⟨365, 323, 324, 4713, 4934⟩,
  ⟨370, 323, 324, 38489, 39305⟩,
  ⟨362, 323, 324, 43489, 44305⟩,
  ⟨354, 323, 324, 48489, 49305⟩,
  ⟨355, 323, 324, 57890, 58111⟩,
  ⟨373, 323, 324, 78128, 78349⟩,
  ⟨357, 323, 324, 111353, 111574⟩,
  ⟨381, 323, 324, 128917, 129138⟩,
  ⟨378, 323, 324, 154818, 155634⟩,
  ⟨355, 323, 324, 1057890, 1058111⟩,
  ⟨369, 323, 325, 4492, 4713⟩,
  ⟨377, 323, 325, 61274, 61495⟩,
  ⟨361, 323, 325, 128696, 128917⟩,
  ⟨353, 323, 0, 4271, 4492⟩,
  ⟨359, 323, 0, 46211, 46432⟩,
  ⟨359, 323, 0, 1046211, 1046432⟩,
  ⟨356, 323, 331, 33253, 33679⟩,
  ⟨376, 323, 331, 51769, 52195⟩,
  ⟨372, 323, 331, 56769, 57195⟩,
  ⟨380, 323, 331, 72337, 72763⟩,
  ⟨368, 323, 331, 519971, 520397⟩,
  ⟨352, 323, 331, 1007591, 1008017⟩,
  ⟨364, 323, 331, 1014843, 1015269⟩,
  ⟨360, 323, 331, 1036917, 1037343⟩,
  ⟨356, 324, 323, 29727, 30153⟩,
  ⟨359, 324, 323, 42890, 43111⟩,
  ⟨372, 324, 323, 53243, 53669⟩,
  ⟨380, 324, 323, 68811, 69237⟩,
  ⟨364, 324, 323, 1011317, 1011743⟩,
  ⟨359, 324, 323, 1042890, 1043111⟩,
  ⟨365, 324, 326, 8034, 8255⟩,
  ⟨373, 324, 326, 81449, 81670⟩,
  ⟨381, 324, 326, 132238, 132459⟩,
  ⟨355, 324, 42, 61211, 61432⟩,
  ⟨357, 324, 42, 114674, 114895⟩,
  ⟨355, 324, 42, 1061211, 1061432⟩,
  ⟨366, 324, 332, 22465, 23281⟩,
  ⟨382, 324, 332, 30697, 31513⟩,
  ⟨370, 324, 332, 42405, 43221⟩,
  ⟨362, 324, 332, 47405, 48221⟩,
  ⟨354, 324, 332, 52405, 53221⟩,
  ⟨374, 324, 332, 122446, 123262⟩,
  ⟨358, 324, 332, 135171, 135987⟩,
  ⟨378, 324, 332, 158734, 159550⟩,
  ⟨370, 325, 323, 34373, 35189⟩,
  ⟨362, 325, 323, 39373, 40189⟩,
  ⟨376, 325, 323, 48043, 48469⟩,
  ⟨378, 325, 323, 150702, 151518⟩,
  ⟨368, 325, 323, 516245, 516671⟩,
  ⟨360, 325, 323, 1033191, 1033617⟩,
  ⟨363, 325, 326, 101414, 101635⟩,
  ⟨363, 325, 326, 1101414, 1101635⟩,
  ⟨369, 325, 327, 8013, 8234⟩,
  ⟨377, 325, 327, 64795, 65016⟩,
  ⟨361, 325, 84, 132217, 132438⟩,
  ⟨367, 325, 84, 513587, 513808⟩,
  ⟨367, 325, 84, 1513587, 1513808⟩,
  ⟨366, 326, 324, 18349, 19165⟩,
  ⟨382, 326, 324, 26581, 27397⟩,
  ⟨372, 326, 324, 49517, 49943⟩,
  ⟨380, 326, 324, 65085, 65511⟩,
  ⟨374, 326, 324, 118330, 119146⟩,
  ⟨364, 326, 324, 1007591, 1008017⟩,
  ⟨367, 326, 325, 510266, 510487⟩,
  ⟨367, 326, 325, 1510266, 1510487⟩,
  ⟨373, 326, 328, 84970, 85191⟩,
  ⟨381, 326, 328, 135759, 135980⟩,
  ⟨365, 326, 122, 11555, 11776⟩,
  ⟨363, 326, 122, 104735, 104956⟩,
  ⟨363, 326, 122, 1104735, 1104956⟩,
  ⟨370, 327, 325, 30257, 31073⟩,
  ⟨376, 327, 325, 44317, 44743⟩,
  ⟨378, 327, 325, 146586, 147402⟩,
  ⟨368, 327, 325, 512519, 512945⟩,
  ⟨371, 327, 328, 79356, 79577⟩,
  ⟨371, 327, 328, 1079356, 1079577⟩,
  ⟨377, 327, 329, 68316, 68537⟩,
  ⟨369, 327, 161, 11534, 11755⟩,
  ⟨375, 327, 161, 80391, 80612⟩,
  ⟨375, 327, 161, 1080391, 1080612⟩,
  ⟨382, 328, 326, 22465, 23281⟩,
  ⟨372, 328, 326, 45791, 46217⟩,
  ⟨380, 328, 326, 61359, 61785⟩,
  ⟨374, 328, 326, 114214, 115030⟩,
  ⟨375, 328, 327, 77070, 77291⟩,
  ⟨375, 328, 327, 1077070, 1077291⟩,
  ⟨381, 328, 330, 139280, 139501⟩,
  ⟨371, 328, 202, 82677, 82898⟩,
  ⟨373, 328, 202, 88491, 88712⟩,
  ⟨371, 328, 202, 1082677, 1082898⟩,
  ⟨376, 329, 327, 40591, 41017⟩,
  ⟨378, 329, 327, 142470, 143286⟩,
  ⟨379, 329, 330, 510266, 510487⟩,
  ⟨379, 329, 330, 1510266, 1510487⟩,
  ⟨383, 329, 244, 14259, 14480⟩,
  ⟨377, 329, 244, 71837, 72058⟩,
  ⟨383, 329, 244, 1014259, 1014480⟩,
  ⟨382, 330, 328, 18349, 19165⟩,
  ⟨380, 330, 328, 57633, 58059⟩,
  ⟨383, 330, 329, 10938, 11159⟩,
  ⟨383, 330, 329, 1010938, 1011159⟩,
  ⟨381, 330, 284, 142801, 143022⟩,
  ⟨379, 330, 284, 513587, 513808⟩,
  ⟨379, 330, 284, 1513587, 1513808⟩,
  ⟨21, 20, 19, 1000, 5256⟩,
  ⟨21, 20, 19, 1001000, 1005256⟩,
  ⟨34, 30, 29, 1000, 5256⟩,
  ⟨34, 30, 29, 1001000, 1005256⟩,
  ⟨39, 35, 34, 18681, 30841⟩,
  ⟨39, 35, 34, 518681, 530841⟩,
  ⟨39, 35, 34, 1018681, 1030841⟩,
  ⟨39, 35, 34, 1518681, 1530841⟩,
  ⟨2, 6, 5, 1000, 7720⟩,
  ⟨2, 6, 5, 1001000, 1007720⟩,
  ⟨3, 8, 5, 6000, 12720⟩,
  ⟨3, 8, 5, 1006000, 1012720⟩,
  ⟨6, 11, 9, 1000, 7720⟩,
  ⟨6, 11, 9, 251000, 257720⟩,
  ⟨6, 11, 9, 501000, 507720⟩,
  ⟨6, 11, 9, 751000, 757720⟩,
  ⟨6, 11, 9, 1001000, 1007720⟩,
  ⟨6, 11, 9, 1251000, 1257720⟩,
  ⟨6, 11, 9, 1501000, 1507720⟩,
  ⟨6, 11, 9, 1751000, 1757720⟩,
  ⟨13, 16, 14, 1000, 7720⟩,
  ⟨13, 16, 14, 251000, 257720⟩,
  ⟨13, 16, 14, 501000, 507720⟩,
  ⟨13, 16, 14, 751000, 757720⟩,
  ⟨13, 16, 14, 1001000, 1007720⟩,
  ⟨13, 16, 14, 1251000, 1257720⟩,
  ⟨13, 16, 14, 1501000, 1507720⟩,
  ⟨13, 16, 14, 1751000, 1757720⟩,
  ⟨26, 26, 24, 1000, 7720⟩,
  ⟨26, 26, 24, 251000, 257720⟩,
  ⟨26, 26, 24, 501000, 507720⟩,
  ⟨26, 26, 24, 751000, 757720⟩,
  ⟨26, 26, 24, 1001000, 1007720⟩,
  ⟨26, 26, 24, 1251000, 1257720⟩,
  ⟨26, 26, 24, 1501000, 1507720⟩,
  ⟨26, 26, 24, 1751000, 1757720⟩,
  ⟨43, 39, 38, 551576, 558296⟩,
  ⟨43, 39, 38, 1551576, 1558296⟩,
  ⟨44, 41, 38, 16000, 22720⟩,
  ⟨44, 41, 38, 1016000, 1022720⟩,
  ⟨354, 4, 0, 33348, 41508⟩,
  ⟨49, 4, 0, 104031, 106239⟩,
  ⟨47, 3, 0, 110020, 111204⟩,
  ⟨4, 7, 5, 44464, 56304⟩,
  ⟨4, 7, 5, 1044464, 1056304⟩,
  ⟨7, 12, 9, 1000, 12840⟩,
  ⟨7, 12, 9, 1001000, 1012840⟩,
  ⟨14, 17, 14, 1000, 12840⟩,
  ⟨14, 17, 14, 1001000, 1012840⟩,
  ⟨24, 22, 19, 12366, 24206⟩,
  ⟨24, 22, 19, 1012366, 1024206⟩,
  ⟨27, 27, 24, 1000, 12840⟩,
  ⟨27, 27, 24, 1001000, 1012840⟩,
  ⟨37, 32, 29, 43812, 55652⟩,
  ⟨37, 32, 29, 1043812, 1055652⟩,
  ⟨40, 37, 34, 65706, 77546⟩,
  ⟨40, 37, 34, 1065706, 1077546⟩,
  ⟨45, 40, 38, 75040, 86880⟩,
  ⟨45, 40, 38, 1075040, 1086880⟩,
  ⟨22, 23, 19, 24022, 30742⟩,
  ⟨22, 23, 19, 1024022, 1030742⟩,
  ⟨35, 33, 29, 62004, 68724⟩,
  ⟨35, 33, 29, 1062004, 1068724⟩,
  ⟨11, 10, 9, 83305, 85513⟩,
  ⟨5, 10, 9, 85513, 86185⟩,
  ⟨5, 10, 9, 335513, 336185⟩,
  ⟨5, 10, 9, 585513, 586185⟩,
  ⟨5, 10, 9, 835513, 836185⟩,
  ⟨11, 10, 9, 1083305, 1085513⟩,
  ⟨5, 10, 9, 1085513, 1086185⟩,
  ⟨5, 10, 9, 1335513, 1336185⟩,
  ⟨5, 10, 9, 1585513, 1586185⟩,
  ⟨5, 10, 9, 1835513, 1836185⟩,
  ⟨18, 15, 14, 37371, 39579⟩,
  ⟨12, 15, 14, 46176, 46848⟩,
  ⟨12, 15, 14, 296176, 296848⟩,
  ⟨12, 15, 14, 546176, 546848⟩,
  ⟨12, 15, 14, 796176, 796848⟩,
  ⟨18, 15, 14, 1037371, 1039579⟩,
  ⟨12, 15, 14, 1046176, 1046848⟩,
  ⟨12, 15, 14, 1296176, 1296848⟩,
  ⟨12, 15, 14, 1546176, 1546848⟩,
  ⟨12, 15, 14, 1796176, 1796848⟩,
  ⟨31, 25, 24, 53101, 55309⟩,
  ⟨25, 25, 24, 55309, 55981⟩,
  ⟨25, 25, 24, 305309, 305981⟩,
  ⟨25, 25, 24, 555309, 555981⟩,
  ⟨25, 25, 24, 805309, 805981⟩,
  ⟨31, 25, 24, 1053101, 1055309⟩,
  ⟨25, 25, 24, 1055309, 1055981⟩,
  ⟨25, 25, 24, 1305309, 1305981⟩,
  ⟨25, 25, 24, 1555309, 1555981⟩,
  ⟨25, 25, 24, 1805309, 1805981⟩,
  ⟨0, 1, 0, 1000, 1672⟩,
  ⟨1, 1, 0, 6000, 6672⟩,
  ⟨42, 1, 0, 6672, 7344⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨19, 1, 0, 13880, 16088⟩,
  ⟨41, 1, 0, 16088, 16760⟩,
  ⟨10, 1, 0, 19464, 21672⟩,
  ⟨30, 1, 0, 24744, 26952⟩,
  ⟨46, 1, 0, 26952, 35112⟩,
  ⟨32, 1, 0, 35112, 37320⟩,
  ⟨48, 1, 0, 42832, 47088⟩,
  ⟨17, 1, 0, 47088, 49296⟩,
  ⟨355, 1, 0, 49296, 51504⟩,
  ⟨352, 1, 0, 996744, 1001000⟩,
  ⟨0, 1, 0, 1001000, 1001672⟩,
  ⟨1, 1, 0, 1006000, 1006672⟩,
  ⟨42, 1, 0, 1006672, 1007344⟩,
  ⟨19, 1, 0, 1013880, 1016088⟩,
  ⟨41, 1, 0, 1016088, 1016760⟩,
  ⟨10, 1, 0, 1019464, 1021672⟩,
  ⟨30, 1, 0, 1024744, 1026952⟩,
  ⟨32, 1, 0, 1035112, 1037320⟩,
  ⟨17, 1, 0, 1047088, 1049296⟩,
  ⟨355, 1, 0, 1049296, 1051504⟩,
  ⟨20, 21, 19, 7917, 10125⟩,
  ⟨20, 21, 19, 1007917, 1010125⟩,
  ⟨33, 31, 29, 18275, 20483⟩,
  ⟨33, 31, 29, 1018275, 1020483⟩,
  ⟨8, 13, 9, 72546, 79266⟩,
  ⟨8, 13, 9, 1072546, 1079266⟩,
  ⟨15, 18, 14, 3356, 10076⟩,
  ⟨15, 18, 14, 1003356, 1010076⟩,
  ⟨28, 28, 24, 40110, 46830⟩,
  ⟨28, 28, 24, 1040110, 1046830⟩,
  ⟨29, 2, 0, 15232, 21952⟩,
  ⟨16, 2, 0, 21952, 28672⟩,
  ⟨23, 2, 0, 28672, 35392⟩,
  ⟨9, 2, 0, 35392, 42112⟩,
  ⟨36, 2, 0, 42112, 48832⟩,
  ⟨29, 2, 0, 1015232, 1021952⟩,
  ⟨16, 2, 0, 1021952, 1028672⟩,
  ⟨23, 2, 0, 1028672, 1035392⟩,
  ⟨9, 2, 0, 1035392, 1042112⟩,
  ⟨36, 2, 0, 1042112, 1048832⟩,
  ⟨354, 0, 323, 44523, 45339⟩,
  ⟨355, 0, 323, 54519, 54740⟩,
  ⟨352, 0, 323, 1004015, 1004441⟩,
  ⟨355, 0, 323, 1054519, 1054740⟩,
  ⟨48, 0, 4, 50103, 54359⟩,
  ⟨39, 0, 4, 64486, 76646⟩,
  ⟨39, 0, 4, 564486, 576646⟩,
  ⟨39, 0, 4, 1064486, 1076646⟩,
  ⟨39, 0, 4, 1564486, 1576646⟩,
  ⟨46, 0, 3, 38127, 46287⟩,
  ⟨353, 0, 1, 7642, 9850⟩,
  ⟨2, 0, 1, 14582, 15254⟩,
  ⟨3, 0, 1, 19582, 20254⟩,
  ⟨44, 0, 1, 29582, 30254⟩,
  ⟨20, 0, 1, 34582, 36790⟩,
  ⟨33, 0, 1, 39582, 41790⟩,
  ⟨24, 0, 1, 44582, 45766⟩,
  ⟨359, 0, 1, 49582, 51790⟩,
  ⟨18, 0, 1, 58678, 60886⟩,
  ⟨4, 0, 1, 63678, 64862⟩,
  ⟨37, 0, 1, 71694, 72878⟩,
  ⟨31, 0, 1, 79766, 81974⟩,
  ⟨40, 0, 1, 89254, 90438⟩,
  ⟨45, 0, 1, 94254, 95438⟩,
  ⟨11, 0, 1, 99254, 101462⟩,
  ⟨38, 0, 1, 104254, 106462⟩,
  ⟨49, 0, 1, 109254, 111462⟩,
  ⟨47, 0, 1, 114254, 115438⟩,
  ⟨43, 0, 1, 565158, 565830⟩,
  ⟨2, 0, 1, 1014582, 1015254⟩,
  ⟨3, 0, 1, 1019582, 1020254⟩,
  ⟨44, 0, 1, 1029582, 1030254⟩,
  ⟨20, 0, 1, 1034582, 1036790⟩,
  ⟨33, 0, 1, 1039582, 1041790⟩,
  ⟨24, 0, 1, 1044582, 1045766⟩,
  ⟨359, 0, 1, 1049582, 1051790⟩,
  ⟨18, 0, 1, 1058678, 1060886⟩,
  ⟨4, 0, 1, 1063678, 1064862⟩,
  ⟨37, 0, 1, 1071694, 1072878⟩,
  ⟨31, 0, 1, 1079766, 1081974⟩,
  ⟨40, 0, 1, 1089254, 1090438⟩,
  ⟨45, 0, 1, 1094254, 1095438⟩,
  ⟨11, 0, 1, 1099254, 1101462⟩,
  ⟨43, 0, 1, 1565158, 1565830⟩,
  ⟨15, 0, 2, 24582, 31302⟩,
  ⟨22, 0, 2, 49070, 55790⟩,
  ⟨28, 0, 2, 65158, 71878⟩,
  ⟨35, 0, 2, 83230, 89950⟩,
  ⟨8, 0, 2, 89950, 96670⟩,
  ⟨15, 0, 2, 1024582, 1031302⟩,
  ⟨22, 0, 2, 1049070, 1055790⟩,
  ⟨28, 0, 2, 1065158, 1071878⟩,
  ⟨35, 0, 2, 1083230, 1089950⟩,
  ⟨8, 0, 2, 1089950, 1096670⟩,
  ⟨0, 0, 5, 4687, 5359⟩,
  ⟨1, 0, 5, 9687, 10359⟩,
  ⟨19, 0, 5, 19103, 21311⟩,
  ⟨10, 0, 5, 24687, 26895⟩,
  ⟨16, 0, 5, 31687, 32359⟩,
  ⟨23, 0, 5, 38407, 39079⟩,
  ⟨9, 0, 5, 45127, 45799⟩,
  ⟨17, 0, 5, 52311, 54519⟩,
  ⟨0, 0, 5, 1004687, 1005359⟩,
  ⟨1, 0, 5, 1009687, 1010359⟩,
  ⟨19, 0, 5, 1019103, 1021311⟩,
  ⟨10, 0, 5, 1024687, 1026895⟩,
  ⟨16, 0, 5, 1031687, 1032359⟩,
  ⟨23, 0, 5, 1038407, 1039079⟩,
  ⟨9, 0, 5, 1045127, 1045799⟩,
  ⟨17, 0, 5, 1052311, 1054519⟩,
  ⟨42, 0, 38, 10359, 11031⟩,
  ⟨41, 0, 38, 19775, 20447⟩,
  ⟨29, 0, 38, 24967, 25639⟩,
  ⟨30, 0, 38, 29967, 32175⟩,
  ⟨32, 0, 38, 40335, 42543⟩,
  ⟨36, 0, 38, 51847, 52519⟩,
  ⟨42, 0, 38, 1010359, 1011031⟩,
  ⟨41, 0, 38, 1019775, 1020447⟩,
  ⟨29, 0, 38, 1024967, 1025639⟩,
  ⟨30, 0, 38, 1029967, 1032175⟩,
  ⟨32, 0, 38, 1040335, 1042543⟩,
  ⟨36, 0, 38, 1051847, 1052519⟩,
  ⟨0, 5, 6, 8509, 15229⟩,
  ⟨0, 5, 6, 1008509, 1015229⟩,
  ⟨1, 5, 8, 13509, 20229⟩,
  ⟨1, 5, 8, 1013509, 1020229⟩,
  ⟨2, 5, 0, 10760, 11432⟩,
  ⟨3, 5, 0, 15760, 16432⟩,
  ⟨15, 5, 0, 20760, 21432⟩,
  ⟨20, 5, 0, 29224, 31432⟩,
  ⟨24, 5, 0, 40248, 41432⟩,
  ⟨22, 5, 0, 45248, 45920⟩,
  ⟨18, 5, 0, 53320, 55528⟩,
  ⟨4, 5, 0, 59344, 60528⟩,
  ⟨8, 5, 0, 86128, 86800⟩,
  ⟨11, 5, 0, 93896, 96104⟩,
  ⟨2, 5, 0, 1010760, 1011432⟩,
  ⟨3, 5, 0, 1015760, 1016432⟩,
  ⟨15, 5, 0, 1020760, 1021432⟩,
  ⟨20, 5, 0, 1029224, 1031432⟩,
  ⟨24, 5, 0, 1040248, 1041432⟩,
  ⟨22, 5, 0, 1045248, 1045920⟩,
  ⟨18, 5, 0, 1053320, 1055528⟩,
  ⟨4, 5, 0, 1059344, 1060528⟩,
  ⟨8, 5, 0, 1086128, 1086800⟩,
  ⟨11, 5, 0, 1093896, 1096104⟩,
  ⟨19, 5, 9, 24461, 26669⟩,
  ⟨10, 5, 9, 30045, 32253⟩,
  ⟨16, 5, 9, 35509, 36181⟩,
  ⟨23, 5, 9, 42229, 42901⟩,
  ⟨9, 5, 9, 48949, 49621⟩,
  ⟨17, 5, 9, 57669, 59877⟩,
  ⟨19, 5, 9, 1024461, 1026669⟩,
  ⟨10, 5, 9, 1030045, 1032253⟩,
  ⟨16, 5, 9, 1035509, 1036181⟩,
  ⟨23, 5, 9, 1042229, 1042901⟩,
  ⟨9, 5, 9, 1048949, 1049621⟩,
  ⟨17, 5, 9, 1057669, 1059877⟩,
  ⟨9, 9, 11, 52771, 59491⟩,
  ⟨5, 9, 11, 89210, 95930⟩,
  ⟨5, 9, 11, 339210, 345930⟩,
  ⟨5, 9, 11, 589210, 595930⟩,
  ⟨5, 9, 11, 839210, 845930⟩,
  ⟨9, 9, 11, 1052771, 1059491⟩,
  ⟨5, 9, 11, 1089210, 1095930⟩,
  ⟨5, 9, 11, 1339210, 1345930⟩,
  ⟨5, 9, 11, 1589210, 1595930⟩,
  ⟨5, 9, 11, 1839210, 1845930⟩,
  ⟨6, 9, 10, 10760, 11432⟩,
  ⟨7, 9, 10, 15880, 17064⟩,
  ⟨10, 9, 10, 35403, 37611⟩,
  ⟨6, 9, 10, 260760, 261432⟩,
  ⟨6, 9, 10, 510760, 511432⟩,
  ⟨6, 9, 10, 760760, 761432⟩,
  ⟨6, 9, 10, 1010760, 1011432⟩,
  ⟨7, 9, 10, 1015880, 1017064⟩,
  ⟨10, 9, 10, 1035403, 1037611⟩,
  ⟨6, 9, 10, 1260760, 1261432⟩,
  ⟨6, 9, 10, 1510760, 1511432⟩,
  ⟨6, 9, 10, 1760760, 1761432⟩,
  ⟨15, 9, 5, 16938, 17610⟩,
  ⟨20, 9, 5, 23866, 26074⟩,
  ⟨24, 9, 5, 35914, 37098⟩,
  ⟨22, 9, 5, 41426, 42098⟩,
  ⟨18, 9, 5, 47962, 50170⟩,
  ⟨8, 9, 5, 82306, 82978⟩,
  ⟨11, 9, 5, 88538, 90746⟩,
  ⟨15, 9, 5, 1016938, 1017610⟩,
  ⟨20, 9, 5, 1023866, 1026074⟩,
  ⟨24, 9, 5, 1035914, 1037098⟩,
  ⟨22, 9, 5, 1041426, 1042098⟩,
  ⟨18, 9, 5, 1047962, 1050170⟩,
  ⟨8, 9, 5, 1082306, 1082978⟩,
  ⟨11, 9, 5, 1088538, 1090746⟩,
  ⟨19, 9, 14, 29819, 32027⟩,
  ⟨16, 9, 14, 39331, 40003⟩,
  ⟨23, 9, 14, 46051, 46723⟩,
  ⟨17, 9, 14, 63027, 65235⟩,
  ⟨19, 9, 14, 1029819, 1032027⟩,
  ⟨16, 9, 14, 1039331, 1040003⟩
]
def windows2 : List AutoTSN.Window := [
  ⟨23, 9, 14, 1046051, 1046723⟩,
  ⟨17, 9, 14, 1063027, 1065235⟩,
  ⟨16, 14, 16, 43153, 49873⟩,
  ⟨12, 14, 16, 49873, 56593⟩,
  ⟨12, 14, 16, 299873, 306593⟩,
  ⟨12, 14, 16, 549873, 556593⟩,
  ⟨12, 14, 16, 799873, 806593⟩,
  ⟨16, 14, 16, 1043153, 1049873⟩,
  ⟨12, 14, 16, 1049873, 1056593⟩,
  ⟨12, 14, 16, 1299873, 1306593⟩,
  ⟨12, 14, 16, 1549873, 1556593⟩,
  ⟨12, 14, 16, 1799873, 1806593⟩,
  ⟨13, 14, 15, 10760, 11432⟩,
  ⟨14, 14, 15, 15880, 17064⟩,
  ⟨17, 14, 15, 68385, 70593⟩,
  ⟨13, 14, 15, 260760, 261432⟩,
  ⟨13, 14, 15, 510760, 511432⟩,
  ⟨13, 14, 15, 760760, 761432⟩,
  ⟨13, 14, 15, 1010760, 1011432⟩,
  ⟨14, 14, 15, 1015880, 1017064⟩,
  ⟨17, 14, 15, 1068385, 1070593⟩,
  ⟨13, 14, 15, 1260760, 1261432⟩,
  ⟨13, 14, 15, 1510760, 1511432⟩,
  ⟨13, 14, 15, 1760760, 1761432⟩,
  ⟨15, 14, 9, 13116, 13788⟩,
  ⟨20, 14, 9, 18508, 20716⟩,
  ⟨24, 14, 9, 31580, 32764⟩,
  ⟨22, 14, 9, 37604, 38276⟩,
  ⟨18, 14, 9, 42604, 44812⟩,
  ⟨15, 14, 9, 1013116, 1013788⟩,
  ⟨20, 14, 9, 1018508, 1020716⟩,
  ⟨24, 14, 9, 1031580, 1032764⟩,
  ⟨22, 14, 9, 1037604, 1038276⟩,
  ⟨18, 14, 9, 1042604, 1044812⟩,
  ⟨19, 14, 19, 35177, 37385⟩,
  ⟨23, 14, 19, 49873, 50545⟩,
  ⟨19, 14, 19, 1035177, 1037385⟩,
  ⟨23, 14, 19, 1049873, 1050545⟩,
  ⟨21, 19, 21, 8281, 12537⟩,
  ⟨19, 19, 21, 40535, 42743⟩,
  ⟨23, 19, 21, 53695, 54367⟩,
  ⟨21, 19, 21, 1008281, 1012537⟩,
  ⟨19, 19, 21, 1040535, 1042743⟩,
  ⟨23, 19, 21, 1053695, 1054367⟩,
  ⟨20, 19, 14, 13150, 15358⟩,
  ⟨24, 19, 14, 27246, 28430⟩,
  ⟨22, 19, 14, 33782, 34454⟩,
  ⟨20, 19, 14, 1013150, 1015358⟩,
  ⟨24, 19, 14, 1027246, 1028430⟩,
  ⟨22, 19, 14, 1033782, 1034454⟩,
  ⟨29, 24, 26, 40255, 46975⟩,
  ⟨25, 24, 26, 59006, 65726⟩,
  ⟨25, 24, 26, 309006, 315726⟩,
  ⟨25, 24, 26, 559006, 565726⟩,
  ⟨25, 24, 26, 809006, 815726⟩,
  ⟨29, 24, 26, 1040255, 1046975⟩,
  ⟨25, 24, 26, 1059006, 1065726⟩,
  ⟨25, 24, 26, 1309006, 1315726⟩,
  ⟨25, 24, 26, 1559006, 1565726⟩,
  ⟨25, 24, 26, 1809006, 1815726⟩,
  ⟨26, 24, 25, 10760, 11432⟩,
  ⟨27, 24, 25, 15880, 17064⟩,
  ⟨30, 24, 25, 51399, 53607⟩,
  ⟨26, 24, 25, 260760, 261432⟩,
  ⟨26, 24, 25, 510760, 511432⟩,
  ⟨26, 24, 25, 760760, 761432⟩,
  ⟨26, 24, 25, 1010760, 1011432⟩,
  ⟨27, 24, 25, 1015880, 1017064⟩,
  ⟨30, 24, 25, 1051399, 1053607⟩,
  ⟨26, 24, 25, 1260760, 1261432⟩,
  ⟨26, 24, 25, 1510760, 1511432⟩,
  ⟨26, 24, 25, 1760760, 1761432⟩,
  ⟨28, 24, 29, 49870, 50542⟩,
  ⟨31, 24, 29, 58334, 60542⟩,
  ⟨28, 24, 29, 1049870, 1050542⟩,
  ⟨31, 24, 29, 1058334, 1060542⟩,
  ⟨34, 29, 31, 8281, 12537⟩,
  ⟨32, 29, 31, 56409, 58617⟩,
  ⟨36, 29, 31, 63313, 63985⟩,
  ⟨34, 29, 31, 1008281, 1012537⟩,
  ⟨32, 29, 31, 1056409, 1058617⟩,
  ⟨36, 29, 31, 1063313, 1063985⟩,
  ⟨29, 29, 24, 36433, 37105⟩,
  ⟨30, 29, 24, 46041, 48249⟩,
  ⟨29, 29, 24, 1036433, 1037105⟩,
  ⟨30, 29, 24, 1046041, 1048249⟩,
  ⟨33, 29, 34, 23508, 25716⟩,
  ⟨28, 29, 34, 53692, 54364⟩,
  ⟨37, 29, 34, 58692, 59876⟩,
  ⟨31, 29, 34, 63692, 65900⟩,
  ⟨35, 29, 34, 71764, 72436⟩,
  ⟨33, 29, 34, 1023508, 1025716⟩,
  ⟨28, 29, 34, 1053692, 1054364⟩,
  ⟨37, 29, 34, 1058692, 1059876⟩,
  ⟨31, 29, 34, 1063692, 1065900⟩,
  ⟨35, 29, 34, 1071764, 1072436⟩,
  ⟨29, 34, 29, 32611, 33283⟩,
  ⟨30, 34, 29, 40683, 42891⟩,
  ⟨32, 34, 29, 51051, 53259⟩,
  ⟨36, 34, 29, 59491, 60163⟩,
  ⟨29, 34, 29, 1032611, 1033283⟩,
  ⟨30, 34, 29, 1040683, 1042891⟩,
  ⟨32, 34, 29, 1051051, 1053259⟩,
  ⟨36, 34, 29, 1059491, 1060163⟩,
  ⟨33, 34, 38, 28866, 31074⟩,
  ⟨39, 34, 38, 33866, 46026⟩,
  ⟨28, 34, 38, 57514, 58186⟩,
  ⟨37, 34, 38, 63026, 64210⟩,
  ⟨31, 34, 38, 69050, 71258⟩,
  ⟨35, 34, 38, 75586, 76258⟩,
  ⟨40, 34, 38, 80586, 81770⟩,
  ⟨38, 34, 38, 93538, 95746⟩,
  ⟨39, 34, 38, 533866, 546026⟩,
  ⟨33, 34, 38, 1028866, 1031074⟩,
  ⟨39, 34, 38, 1033866, 1046026⟩,
  ⟨28, 34, 38, 1057514, 1058186⟩,
  ⟨37, 34, 38, 1063026, 1064210⟩,
  ⟨31, 34, 38, 1069050, 1071258⟩,
  ⟨35, 34, 38, 1075586, 1076258⟩,
  ⟨40, 34, 38, 1080586, 1081770⟩,
  ⟨39, 34, 38, 1533866, 1546026⟩,
  ⟨41, 38, 39, 23597, 30317⟩,
  ⟨41, 38, 39, 1023597, 1030317⟩,
  ⟨42, 38, 41, 14181, 20901⟩,
  ⟨42, 38, 41, 1014181, 1020901⟩,
  ⟨44, 38, 0, 25760, 26432⟩,
  ⟨33, 38, 0, 34224, 36432⟩,
  ⟨39, 38, 0, 49176, 61336⟩,
  ⟨28, 38, 0, 61336, 62008⟩,
  ⟨37, 38, 0, 67360, 68544⟩,
  ⟨31, 38, 0, 74408, 76616⟩,
  ⟨35, 38, 0, 79408, 80080⟩,
  ⟨40, 38, 0, 84920, 86104⟩,
  ⟨45, 38, 0, 89920, 91104⟩,
  ⟨38, 38, 0, 98896, 101104⟩,
  ⟨39, 38, 0, 549176, 561336⟩,
  ⟨43, 38, 0, 561336, 562008⟩,
  ⟨44, 38, 0, 1025760, 1026432⟩,
  ⟨33, 38, 0, 1034224, 1036432⟩,
  ⟨39, 38, 0, 1049176, 1061336⟩,
  ⟨28, 38, 0, 1061336, 1062008⟩,
  ⟨37, 38, 0, 1067360, 1068544⟩,
  ⟨31, 38, 0, 1074408, 1076616⟩,
  ⟨35, 38, 0, 1079408, 1080080⟩,
  ⟨40, 38, 0, 1084920, 1086104⟩,
  ⟨45, 38, 0, 1089920, 1091104⟩,
  ⟨39, 38, 0, 1549176, 1561336⟩,
  ⟨43, 38, 0, 1561336, 1562008⟩,
  ⟨29, 38, 34, 28789, 29461⟩,
  ⟨30, 38, 34, 35325, 37533⟩,
  ⟨32, 38, 34, 45693, 47901⟩,
  ⟨36, 38, 34, 55669, 56341⟩,
  ⟨29, 38, 34, 1028789, 1029461⟩,
  ⟨30, 38, 34, 1035325, 1037533⟩,
  ⟨32, 38, 34, 1045693, 1047901⟩,
  ⟨36, 38, 34, 1055669, 1056341⟩,
  ⟨38, 36, 34, 88305, 90513⟩,
  ⟨69, 62, 61, 1000, 5256⟩,
  ⟨69, 62, 61, 1001000, 1005256⟩,
  ⟨86, 77, 76, 28681, 40841⟩,
  ⟨86, 77, 76, 528681, 540841⟩,
  ⟨86, 77, 76, 1028681, 1040841⟩,
  ⟨86, 77, 76, 1528681, 1540841⟩,
  ⟨52, 48, 47, 1000, 7720⟩,
  ⟨52, 48, 47, 1001000, 1007720⟩,
  ⟨53, 50, 47, 6000, 12720⟩,
  ⟨53, 50, 47, 1006000, 1012720⟩,
  ⟨90, 81, 80, 561576, 568296⟩,
  ⟨90, 81, 80, 1561576, 1568296⟩,
  ⟨91, 83, 80, 16000, 22720⟩,
  ⟨91, 83, 80, 1016000, 1022720⟩,
  ⟨96, 46, 42, 117822, 120030⟩,
  ⟨358, 46, 42, 120030, 128190⟩,
  ⟨94, 45, 42, 1000, 2184⟩,
  ⟨54, 49, 47, 72480, 84320⟩,
  ⟨54, 49, 47, 1072480, 1084320⟩,
  ⟨60, 54, 51, 57122, 68962⟩,
  ⟨60, 54, 51, 1057122, 1068962⟩,
  ⟨66, 59, 56, 42724, 54564⟩,
  ⟨66, 59, 56, 1042724, 1054564⟩,
  ⟨72, 64, 61, 27366, 39206⟩,
  ⟨72, 64, 61, 1027366, 1039206⟩,
  ⟨78, 69, 66, 43454, 55294⟩,
  ⟨78, 69, 66, 1043454, 1055294⟩,
  ⟨84, 74, 71, 58812, 70652⟩,
  ⟨84, 74, 71, 1058812, 1070652⟩,
  ⟨87, 79, 76, 73658, 85498⟩,
  ⟨87, 79, 76, 1073658, 1085498⟩,
  ⟨92, 82, 80, 82992, 94832⟩,
  ⟨92, 82, 80, 1082992, 1094832⟩,
  ⟨70, 65, 61, 39022, 45742⟩,
  ⟨70, 65, 61, 1039022, 1045742⟩,
  ⟨50, 43, 42, 1000, 1672⟩,
  ⟨88, 43, 42, 1672, 2344⟩,
  ⟨51, 43, 42, 6000, 6672⟩,
  ⟨89, 43, 42, 6672, 7344⟩,
  ⟨67, 43, 42, 9464, 11672⟩,
  ⟨73, 43, 42, 11672, 13880⟩,
  ⟨61, 43, 42, 14464, 16672⟩,
  ⟨79, 43, 42, 16672, 18880⟩
]
def windows3 : List AutoTSN.Window := [
  ⟨356, 43, 42, 18880, 23136⟩,
  ⟨359, 43, 42, 34296, 36504⟩,
  ⟨55, 43, 42, 36504, 38712⟩,
  ⟨95, 43, 42, 996744, 1001000⟩,
  ⟨50, 43, 42, 1001000, 1001672⟩,
  ⟨88, 43, 42, 1001672, 1002344⟩,
  ⟨51, 43, 42, 1006000, 1006672⟩,
  ⟨89, 43, 42, 1006672, 1007344⟩,
  ⟨67, 43, 42, 1009464, 1011672⟩,
  ⟨73, 43, 42, 1011672, 1013880⟩,
  ⟨61, 43, 42, 1014464, 1016672⟩,
  ⟨79, 43, 42, 1016672, 1018880⟩,
  ⟨93, 43, 42, 1018880, 1027040⟩,
  ⟨359, 43, 42, 1034296, 1036504⟩,
  ⟨55, 43, 42, 1036504, 1038712⟩,
  ⟨56, 52, 51, 38633, 40841⟩,
  ⟨57, 52, 51, 40841, 42025⟩,
  ⟨56, 52, 51, 1038633, 1040841⟩,
  ⟨57, 52, 51, 1040841, 1042025⟩,
  ⟨62, 57, 56, 23275, 25483⟩,
  ⟨63, 57, 56, 25483, 26667⟩,
  ⟨62, 57, 56, 1023275, 1025483⟩,
  ⟨63, 57, 56, 1025483, 1026667⟩,
  ⟨68, 63, 61, 7917, 10125⟩,
  ⟨68, 63, 61, 1007917, 1010125⟩,
  ⟨74, 67, 66, 12917, 15125⟩,
  ⟨75, 67, 66, 15125, 16309⟩,
  ⟨74, 67, 66, 1012917, 1015125⟩,
  ⟨75, 67, 66, 1015125, 1016309⟩,
  ⟨80, 72, 71, 28275, 30483⟩,
  ⟨81, 72, 71, 30483, 31667⟩,
  ⟨80, 72, 71, 1028275, 1030483⟩,
  ⟨81, 72, 71, 1030483, 1031667⟩,
  ⟨59, 55, 51, 80498, 87218⟩,
  ⟨59, 55, 51, 1080498, 1087218⟩,
  ⟨65, 60, 56, 3356, 10076⟩,
  ⟨65, 60, 56, 1003356, 1010076⟩,
  ⟨77, 70, 66, 55110, 61830⟩,
  ⟨77, 70, 66, 1055110, 1061830⟩,
  ⟨83, 75, 71, 69956, 76676⟩,
  ⟨83, 75, 71, 1069956, 1076676⟩,
  ⟨71, 44, 42, 21488, 28208⟩,
  ⟨71, 44, 42, 1021488, 1028208⟩,
  ⟨356, 42, 324, 26151, 26577⟩,
  ⟨359, 42, 324, 39519, 39740⟩,
  ⟨358, 42, 324, 131205, 132021⟩,
  ⟨359, 42, 324, 1039519, 1039740⟩,
  ⟨86, 42, 46, 74486, 86646⟩,
  ⟨64, 42, 46, 110070, 114326⟩,
  ⟨76, 42, 46, 117326, 121582⟩,
  ⟨82, 42, 46, 122326, 126582⟩,
  ⟨86, 42, 46, 574486, 586646⟩,
  ⟨58, 42, 46, 586646, 590902⟩,
  ⟨95, 42, 46, 1004015, 1008271⟩,
  ⟨86, 42, 46, 1074486, 1086646⟩,
  ⟨86, 42, 46, 1574486, 1586646⟩,
  ⟨93, 42, 45, 1030055, 1038215⟩,
  ⟨94, 42, 43, 5234, 6418⟩,
  ⟨52, 42, 43, 14582, 15254⟩,
  ⟨53, 42, 43, 19582, 20254⟩,
  ⟨91, 42, 43, 29582, 30254⟩,
  ⟨68, 42, 43, 34582, 36790⟩,
  ⟨74, 42, 43, 39582, 41790⟩,
  ⟨62, 42, 43, 44582, 46790⟩,
  ⟨80, 42, 43, 49582, 51790⟩,
  ⟨56, 42, 43, 54582, 56790⟩,
  ⟨72, 42, 43, 59582, 60766⟩,
  ⟨355, 42, 43, 64582, 66790⟩,
  ⟨66, 42, 43, 70606, 71790⟩,
  ⟨78, 42, 43, 75670, 76854⟩,
  ⟨60, 42, 43, 80670, 81854⟩,
  ⟨84, 42, 43, 86694, 87878⟩,
  ⟨54, 42, 43, 91694, 92878⟩,
  ⟨87, 42, 43, 97206, 98390⟩,
  ⟨92, 42, 43, 102206, 103390⟩,
  ⟨85, 42, 43, 108230, 110438⟩,
  ⟨357, 42, 43, 118045, 120253⟩,
  ⟨96, 42, 43, 123045, 125253⟩,
  ⟨90, 42, 43, 575158, 575830⟩,
  ⟨52, 42, 43, 1014582, 1015254⟩,
  ⟨53, 42, 43, 1019582, 1020254⟩,
  ⟨91, 42, 43, 1029582, 1030254⟩,
  ⟨68, 42, 43, 1034582, 1036790⟩,
  ⟨74, 42, 43, 1039582, 1041790⟩,
  ⟨62, 42, 43, 1044582, 1046790⟩,
  ⟨80, 42, 43, 1049582, 1051790⟩,
  ⟨56, 42, 43, 1054582, 1056790⟩,
  ⟨72, 42, 43, 1059582, 1060766⟩,
  ⟨355, 42, 43, 1064582, 1066790⟩,
  ⟨66, 42, 43, 1070606, 1071790⟩,
  ⟨78, 42, 43, 1075670, 1076854⟩,
  ⟨60, 42, 43, 1080670, 1081854⟩,
  ⟨84, 42, 43, 1086694, 1087878⟩,
  ⟨54, 42, 43, 1091694, 1092878⟩,
  ⟨87, 42, 43, 1097206, 1098390⟩,
  ⟨92, 42, 43, 1102206, 1103390⟩,
  ⟨90, 42, 43, 1575158, 1575830⟩,
  ⟨65, 42, 44, 24582, 31302⟩,
  ⟨70, 42, 44, 64070, 70790⟩,
  ⟨77, 42, 44, 80158, 86878⟩,
  ⟨83, 42, 44, 91182, 97902⟩,
  ⟨59, 42, 44, 97902, 104622⟩,
  ⟨65, 42, 44, 1024582, 1031302⟩,
  ⟨70, 42, 44, 1064070, 1070790⟩,
  ⟨77, 42, 44, 1080158, 1086878⟩,
  ⟨83, 42, 44, 1091182, 1097902⟩,
  ⟨59, 42, 44, 1097902, 1104622⟩,
  ⟨50, 42, 47, 4687, 5359⟩,
  ⟨51, 42, 47, 9687, 10359⟩,
  ⟨67, 42, 47, 14687, 16895⟩,
  ⟨61, 42, 47, 19687, 21895⟩,
  ⟨71, 42, 47, 31223, 31895⟩,
  ⟨55, 42, 47, 41727, 43935⟩,
  ⟨50, 42, 47, 1004687, 1005359⟩,
  ⟨51, 42, 47, 1009687, 1010359⟩,
  ⟨67, 42, 47, 1014687, 1016895⟩,
  ⟨61, 42, 47, 1019687, 1021895⟩,
  ⟨71, 42, 47, 1031223, 1031895⟩,
  ⟨55, 42, 47, 1041727, 1043935⟩,
  ⟨88, 42, 80, 5359, 6031⟩,
  ⟨89, 42, 80, 10359, 11031⟩,
  ⟨73, 42, 80, 16895, 19103⟩,
  ⟨79, 42, 80, 21895, 24103⟩,
  ⟨88, 42, 80, 1005359, 1006031⟩,
  ⟨89, 42, 80, 1010359, 1011031⟩,
  ⟨73, 42, 80, 1016895, 1019103⟩,
  ⟨79, 42, 80, 1021895, 1024103⟩,
  ⟨50, 47, 48, 8509, 15229⟩,
  ⟨50, 47, 48, 1008509, 1015229⟩,
  ⟨51, 47, 50, 13509, 20229⟩,
  ⟨51, 47, 50, 1013509, 1020229⟩,
  ⟨52, 47, 42, 10760, 11432⟩,
  ⟨53, 47, 42, 15760, 16432⟩,
  ⟨65, 47, 42, 20760, 21432⟩,
  ⟨68, 47, 42, 29224, 31432⟩,
  ⟨62, 47, 42, 39224, 41432⟩,
  ⟨56, 47, 42, 49224, 51432⟩,
  ⟨72, 47, 42, 55248, 56432⟩,
  ⟨70, 47, 42, 60248, 60920⟩,
  ⟨66, 47, 42, 66272, 67456⟩,
  ⟨60, 47, 42, 76336, 77520⟩,
  ⟨54, 47, 42, 87360, 88544⟩,
  ⟨59, 47, 42, 94080, 94752⟩,
  ⟨64, 47, 42, 102664, 106920⟩,
  ⟨58, 47, 42, 579240, 583496⟩,
  ⟨52, 47, 42, 1010760, 1011432⟩,
  ⟨53, 47, 42, 1015760, 1016432⟩,
  ⟨65, 47, 42, 1020760, 1021432⟩,
  ⟨68, 47, 42, 1029224, 1031432⟩,
  ⟨62, 47, 42, 1039224, 1041432⟩,
  ⟨56, 47, 42, 1049224, 1051432⟩,
  ⟨72, 47, 42, 1055248, 1056432⟩,
  ⟨70, 47, 42, 1060248, 1060920⟩,
  ⟨66, 47, 42, 1066272, 1067456⟩,
  ⟨60, 47, 42, 1076336, 1077520⟩,
  ⟨54, 47, 42, 1087360, 1088544⟩,
  ⟨59, 47, 42, 1094080, 1094752⟩,
  ⟨67, 47, 51, 20045, 22253⟩,
  ⟨61, 47, 51, 25045, 27253⟩,
  ⟨71, 47, 51, 35045, 35717⟩,
  ⟨55, 47, 51, 47085, 49293⟩,
  ⟨67, 47, 51, 1020045, 1022253⟩,
  ⟨61, 47, 51, 1025045, 1027253⟩,
  ⟨71, 47, 51, 1035045, 1035717⟩,
  ⟨55, 47, 51, 1047085, 1049293⟩,
  ⟨55, 51, 52, 52443, 54651⟩,
  ⟨55, 51, 52, 1052443, 1054651⟩,
  ⟨65, 51, 47, 16938, 17610⟩,
  ⟨68, 51, 47, 23866, 26074⟩,
  ⟨62, 51, 47, 33866, 36074⟩,
  ⟨56, 51, 47, 43866, 46074⟩,
  ⟨72, 51, 47, 50914, 52098⟩,
  ⟨70, 51, 47, 56426, 57098⟩,
  ⟨66, 51, 47, 61938, 63122⟩,
  ⟨60, 51, 47, 72002, 73186⟩,
  ⟨59, 51, 47, 90258, 90930⟩,
  ⟨64, 51, 47, 95258, 99514⟩,
  ⟨58, 51, 47, 571834, 576090⟩,
  ⟨65, 51, 47, 1016938, 1017610⟩,
  ⟨68, 51, 47, 1023866, 1026074⟩,
  ⟨62, 51, 47, 1033866, 1036074⟩,
  ⟨56, 51, 47, 1043866, 1046074⟩,
  ⟨72, 51, 47, 1050914, 1052098⟩,
  ⟨70, 51, 47, 1056426, 1057098⟩,
  ⟨66, 51, 47, 1061938, 1063122⟩,
  ⟨60, 51, 47, 1072002, 1073186⟩,
  ⟨59, 51, 47, 1090258, 1090930⟩,
  ⟨67, 51, 56, 25403, 27611⟩,
  ⟨61, 51, 56, 30403, 32611⟩,
  ⟨71, 51, 56, 38867, 39539⟩,
  ⟨67, 51, 56, 1025403, 1027611⟩,
  ⟨61, 51, 56, 1030403, 1032611⟩,
  ⟨71, 51, 56, 1038867, 1039539⟩,
  ⟨57, 51, 53, 45050, 46234⟩,
  ⟨57, 51, 53, 1045050, 1046234⟩,
  ⟨61, 56, 57, 35761, 37969⟩,
  ⟨61, 56, 57, 1035761, 1037969⟩,
  ⟨65, 56, 51, 13116, 13788⟩,
  ⟨68, 56, 51, 18508, 20716⟩,
  ⟨62, 56, 51, 28508, 30716⟩
]
def windows4 : List AutoTSN.Window := [
  ⟨72, 56, 51, 46580, 47764⟩,
  ⟨70, 56, 51, 52604, 53276⟩,
  ⟨66, 56, 51, 57604, 58788⟩,
  ⟨64, 56, 51, 87852, 92108⟩,
  ⟨65, 56, 51, 1013116, 1013788⟩,
  ⟨68, 56, 51, 1018508, 1020716⟩,
  ⟨62, 56, 51, 1028508, 1030716⟩,
  ⟨72, 56, 51, 1046580, 1047764⟩,
  ⟨70, 56, 51, 1052604, 1053276⟩,
  ⟨66, 56, 51, 1057604, 1058788⟩,
  ⟨67, 56, 61, 30761, 32969⟩,
  ⟨71, 56, 61, 42689, 43361⟩,
  ⟨67, 56, 61, 1030761, 1032969⟩,
  ⟨71, 56, 61, 1042689, 1043361⟩,
  ⟨63, 56, 58, 29692, 30876⟩,
  ⟨63, 56, 58, 1029692, 1030876⟩,
  ⟨69, 61, 63, 8281, 12537⟩,
  ⟨67, 61, 63, 36119, 38327⟩,
  ⟨71, 61, 63, 46511, 47183⟩,
  ⟨69, 61, 63, 1008281, 1012537⟩,
  ⟨67, 61, 63, 1036119, 1038327⟩,
  ⟨71, 61, 63, 1046511, 1047183⟩,
  ⟨68, 61, 56, 13150, 15358⟩,
  ⟨72, 61, 56, 42246, 43430⟩,
  ⟨70, 61, 56, 48782, 49454⟩,
  ⟨68, 61, 56, 1013150, 1015358⟩,
  ⟨72, 61, 56, 1042246, 1043430⟩,
  ⟨70, 61, 56, 1048782, 1049454⟩,
  ⟨73, 66, 67, 38327, 40535⟩,
  ⟨73, 66, 67, 1038327, 1040535⟩,
  ⟨74, 66, 71, 18150, 20358⟩,
  ⟨78, 66, 71, 58334, 59518⟩,
  ⟨77, 66, 71, 64870, 65542⟩,
  ⟨76, 66, 71, 87702, 91958⟩,
  ⟨74, 66, 71, 1018150, 1020358⟩,
  ⟨78, 66, 71, 1058334, 1059518⟩,
  ⟨77, 66, 71, 1064870, 1065542⟩,
  ⟨75, 66, 68, 19334, 20518⟩,
  ⟨75, 66, 68, 1019334, 1020518⟩,
  ⟨79, 71, 72, 37969, 40177⟩,
  ⟨79, 71, 72, 1037969, 1040177⟩,
  ⟨73, 71, 66, 32969, 35177⟩,
  ⟨73, 71, 66, 1032969, 1035177⟩,
  ⟨74, 71, 76, 23508, 25716⟩,
  ⟨80, 71, 76, 33508, 35716⟩,
  ⟨78, 71, 76, 62668, 63852⟩,
  ⟨77, 71, 76, 68692, 69364⟩,
  ⟨84, 71, 76, 73692, 74876⟩,
  ⟨83, 71, 76, 79716, 80388⟩,
  ⟨76, 71, 76, 95108, 99364⟩,
  ⟨82, 71, 76, 100108, 104364⟩,
  ⟨74, 71, 76, 1023508, 1025716⟩,
  ⟨80, 71, 76, 1033508, 1035716⟩,
  ⟨78, 71, 76, 1062668, 1063852⟩,
  ⟨77, 71, 76, 1068692, 1069364⟩,
  ⟨84, 71, 76, 1073692, 1074876⟩,
  ⟨83, 71, 76, 1079716, 1080388⟩,
  ⟨81, 71, 73, 34692, 35876⟩,
  ⟨81, 71, 73, 1034692, 1035876⟩,
  ⟨73, 76, 71, 27611, 29819⟩,
  ⟨79, 76, 71, 32611, 34819⟩,
  ⟨73, 76, 71, 1027611, 1029819⟩,
  ⟨79, 76, 71, 1032611, 1034819⟩,
  ⟨74, 76, 80, 28866, 31074⟩,
  ⟨80, 76, 80, 38866, 41074⟩,
  ⟨86, 76, 80, 43866, 56026⟩,
  ⟨78, 76, 80, 67002, 68186⟩,
  ⟨77, 76, 80, 72514, 73186⟩,
  ⟨84, 76, 80, 78026, 79210⟩,
  ⟨83, 76, 80, 83538, 84210⟩,
  ⟨87, 76, 80, 88538, 89722⟩,
  ⟨85, 76, 80, 97514, 99722⟩,
  ⟨76, 76, 80, 102514, 106770⟩,
  ⟨82, 76, 80, 107514, 111770⟩,
  ⟨86, 76, 80, 543866, 556026⟩,
  ⟨74, 76, 80, 1028866, 1031074⟩,
  ⟨80, 76, 80, 1038866, 1041074⟩,
  ⟨86, 76, 80, 1043866, 1056026⟩,
  ⟨78, 76, 80, 1067002, 1068186⟩,
  ⟨77, 76, 80, 1072514, 1073186⟩,
  ⟨84, 76, 80, 1078026, 1079210⟩,
  ⟨83, 76, 80, 1083538, 1084210⟩,
  ⟨87, 76, 80, 1088538, 1089722⟩,
  ⟨86, 76, 80, 1543866, 1556026⟩,
  ⟨88, 80, 81, 9181, 15901⟩,
  ⟨88, 80, 81, 1009181, 1015901⟩,
  ⟨89, 80, 83, 14181, 20901⟩,
  ⟨89, 80, 83, 1014181, 1020901⟩,
  ⟨91, 80, 42, 25760, 26432⟩,
  ⟨74, 80, 42, 34224, 36432⟩,
  ⟨80, 80, 42, 44224, 46432⟩,
  ⟨86, 80, 42, 59176, 71336⟩,
  ⟨78, 80, 42, 71336, 72520⟩,
  ⟨77, 80, 42, 76336, 77008⟩,
  ⟨84, 80, 42, 82360, 83544⟩,
  ⟨83, 80, 42, 87360, 88032⟩,
  ⟨87, 80, 42, 92872, 94056⟩,
  ⟨92, 80, 42, 97872, 99056⟩,
  ⟨85, 80, 42, 102872, 105080⟩,
  ⟨76, 80, 42, 109920, 114176⟩,
  ⟨82, 80, 42, 114920, 119176⟩,
  ⟨86, 80, 42, 559176, 571336⟩,
  ⟨90, 80, 42, 571336, 572008⟩,
  ⟨91, 80, 42, 1025760, 1026432⟩,
  ⟨74, 80, 42, 1034224, 1036432⟩,
  ⟨80, 80, 42, 1044224, 1046432⟩,
  ⟨86, 80, 42, 1059176, 1071336⟩,
  ⟨78, 80, 42, 1071336, 1072520⟩,
  ⟨77, 80, 42, 1076336, 1077008⟩,
  ⟨84, 80, 42, 1082360, 1083544⟩,
  ⟨83, 80, 42, 1087360, 1088032⟩,
  ⟨87, 80, 42, 1092872, 1094056⟩,
  ⟨92, 80, 42, 1097872, 1099056⟩,
  ⟨86, 80, 42, 1559176, 1571336⟩,
  ⟨90, 80, 42, 1571336, 1572008⟩,
  ⟨73, 80, 76, 22253, 24461⟩,
  ⟨79, 80, 76, 27253, 29461⟩,
  ⟨73, 80, 76, 1022253, 1024461⟩,
  ⟨79, 80, 76, 1027253, 1029461⟩,
  ⟨85, 78, 76, 92281, 94489⟩,
  ⟨58, 53, 51, 564553, 568809⟩,
  ⟨64, 58, 56, 80571, 84827⟩,
  ⟨76, 68, 66, 80421, 84677⟩,
  ⟨82, 73, 71, 92827, 97083⟩,
  ⟨128, 119, 118, 119997, 122205⟩,
  ⟨112, 102, 101, 1000, 5256⟩,
  ⟨112, 102, 101, 1001000, 1005256⟩,
  ⟨121, 111, 110, 18681, 30841⟩,
  ⟨121, 111, 110, 518681, 530841⟩,
  ⟨121, 111, 110, 1018681, 1030841⟩,
  ⟨121, 111, 110, 1518681, 1530841⟩,
  ⟨130, 121, 118, 1000, 3208⟩,
  ⟨130, 121, 118, 1001000, 1003208⟩,
  ⟨99, 90, 89, 14822, 21542⟩,
  ⟨99, 90, 89, 1014822, 1021542⟩,
  ⟨100, 92, 89, 19822, 26542⟩,
  ⟨100, 92, 89, 1019822, 1026542⟩,
  ⟨125, 115, 114, 563064, 569784⟩,
  ⟨125, 115, 114, 1563064, 1569784⟩,
  ⟨126, 117, 114, 6000, 12720⟩,
  ⟨126, 117, 114, 1006000, 1012720⟩,
  ⟨135, 88, 84, 1000, 3208⟩,
  ⟨362, 88, 84, 24232, 32392⟩,
  ⟨133, 87, 84, 136354, 137538⟩,
  ⟨101, 91, 89, 76766, 88606⟩,
  ⟨101, 91, 89, 1076766, 1088606⟩,
  ⟨105, 96, 93, 52416, 64256⟩,
  ⟨105, 96, 93, 1052416, 1064256⟩,
  ⟨109, 100, 97, 43082, 54922⟩,
  ⟨109, 100, 97, 1043082, 1054922⟩,
  ⟨115, 104, 101, 27724, 39564⟩,
  ⟨115, 104, 101, 1027724, 1039564⟩,
  ⟨119, 109, 106, 48764, 60604⟩,
  ⟨119, 109, 106, 1048764, 1060604⟩,
  ⟨122, 113, 110, 58098, 69938⟩,
  ⟨122, 113, 110, 1058098, 1069938⟩,
  ⟨127, 116, 114, 67432, 79272⟩,
  ⟨127, 116, 114, 1067432, 1079272⟩,
  ⟨131, 120, 118, 81766, 93606⟩,
  ⟨131, 120, 118, 1081766, 1093606⟩,
  ⟨113, 105, 101, 39380, 46100⟩,
  ⟨113, 105, 101, 1039380, 1046100⟩,
  ⟨123, 85, 84, 1000, 1672⟩,
  ⟨97, 85, 84, 1672, 2344⟩,
  ⟨124, 85, 84, 6000, 6672⟩,
  ⟨98, 85, 84, 6672, 7344⟩,
  ⟨110, 85, 84, 10136, 12344⟩,
  ⟨116, 85, 84, 12344, 14552⟩,
  ⟨106, 85, 84, 15136, 17344⟩,
  ⟨129, 85, 84, 17344, 19552⟩,
  ⟨102, 85, 84, 20136, 22344⟩,
  ⟨132, 85, 84, 22344, 30504⟩,
  ⟨363, 85, 84, 92820, 95028⟩,
  ⟨134, 85, 84, 95028, 99284⟩,
  ⟨123, 85, 84, 1001000, 1001672⟩,
  ⟨97, 85, 84, 1001672, 1002344⟩,
  ⟨124, 85, 84, 1006000, 1006672⟩,
  ⟨98, 85, 84, 1006672, 1007344⟩,
  ⟨110, 85, 84, 1010136, 1012344⟩,
  ⟨116, 85, 84, 1012344, 1014552⟩,
  ⟨106, 85, 84, 1015136, 1017344⟩,
  ⟨102, 85, 84, 1020136, 1022344⟩,
  ⟨360, 85, 84, 1022344, 1026600⟩,
  ⟨363, 85, 84, 1092820, 1095028⟩,
  ⟨103, 94, 93, 38991, 41199⟩,
  ⟨103, 94, 93, 1038991, 1041199⟩,
  ⟨107, 98, 97, 28633, 30841⟩,
  ⟨107, 98, 97, 1028633, 1030841⟩,
  ⟨111, 103, 101, 13275, 15483⟩,
  ⟨111, 103, 101, 1013275, 1015483⟩,
  ⟨117, 107, 106, 18275, 20483⟩,
  ⟨117, 107, 106, 1018275, 1020483⟩,
  ⟨114, 86, 84, 22160, 28880⟩,
  ⟨114, 86, 84, 1022160, 1028880⟩,
  ⟨362, 84, 325, 35407, 36223⟩,
  ⟨363, 84, 325, 98043, 98264⟩,
  ⟨360, 84, 325, 1029615, 1030041⟩,
  ⟨363, 84, 325, 1098043, 1098264⟩,
  ⟨121, 84, 88, 79796, 91956⟩,
  ⟨134, 84, 88, 102299, 106555⟩
]
def windows5 : List AutoTSN.Window := [
  ⟨121, 84, 88, 579796, 591956⟩,
  ⟨121, 84, 88, 1079796, 1091956⟩,
  ⟨121, 84, 88, 1579796, 1591956⟩,
  ⟨132, 84, 87, 33519, 41679⟩,
  ⟨135, 84, 85, 6223, 8431⟩,
  ⟨130, 84, 85, 11591, 13799⟩,
  ⟨126, 84, 85, 23404, 24076⟩,
  ⟨99, 84, 85, 28404, 29076⟩,
  ⟨100, 84, 85, 33404, 34076⟩,
  ⟨111, 84, 85, 39940, 42148⟩,
  ⟨117, 84, 85, 44940, 47148⟩,
  ⟨107, 84, 85, 49940, 52148⟩,
  ⟨103, 84, 85, 54940, 57148⟩,
  ⟨115, 84, 85, 59940, 61124⟩,
  ⟨109, 84, 85, 70964, 72148⟩,
  ⟨105, 84, 85, 75964, 77148⟩,
  ⟨119, 84, 85, 80980, 82164⟩,
  ⟨122, 84, 85, 85980, 87164⟩,
  ⟨127, 84, 85, 90980, 92164⟩,
  ⟨101, 84, 85, 95980, 97164⟩,
  ⟨131, 84, 85, 100980, 102164⟩,
  ⟨118, 84, 85, 105980, 106652⟩,
  ⟨120, 84, 85, 115588, 117796⟩,
  ⟨108, 84, 85, 120588, 121260⟩,
  ⟨104, 84, 85, 125588, 126260⟩,
  ⟨128, 84, 85, 130588, 132796⟩,
  ⟨361, 84, 85, 135588, 137796⟩,
  ⟨133, 84, 85, 140588, 141772⟩,
  ⟨367, 84, 85, 516958, 519166⟩,
  ⟨125, 84, 85, 580468, 581140⟩,
  ⟨130, 84, 85, 1011591, 1013799⟩,
  ⟨126, 84, 85, 1023404, 1024076⟩,
  ⟨99, 84, 85, 1028404, 1029076⟩,
  ⟨100, 84, 85, 1033404, 1034076⟩,
  ⟨111, 84, 85, 1039940, 1042148⟩,
  ⟨117, 84, 85, 1044940, 1047148⟩,
  ⟨107, 84, 85, 1049940, 1052148⟩,
  ⟨103, 84, 85, 1054940, 1057148⟩,
  ⟨115, 84, 85, 1059940, 1061124⟩,
  ⟨109, 84, 85, 1070964, 1072148⟩,
  ⟨105, 84, 85, 1075964, 1077148⟩,
  ⟨119, 84, 85, 1080980, 1082164⟩,
  ⟨122, 84, 85, 1085980, 1087164⟩,
  ⟨127, 84, 85, 1090980, 1092164⟩,
  ⟨101, 84, 85, 1095980, 1097164⟩,
  ⟨131, 84, 85, 1100980, 1102164⟩,
  ⟨367, 84, 85, 1516958, 1519166⟩,
  ⟨125, 84, 85, 1580468, 1581140⟩,
  ⟨113, 84, 86, 64428, 71148⟩,
  ⟨113, 84, 86, 1064428, 1071148⟩,
  ⟨97, 84, 89, 5359, 6031⟩,
  ⟨98, 84, 89, 10359, 11031⟩,
  ⟨110, 84, 89, 15359, 17567⟩,
  ⟨106, 84, 89, 20359, 22567⟩,
  ⟨102, 84, 89, 25359, 27567⟩,
  ⟨114, 84, 89, 31895, 32567⟩,
  ⟨97, 84, 89, 1005359, 1006031⟩,
  ⟨98, 84, 89, 1010359, 1011031⟩,
  ⟨110, 84, 89, 1015359, 1017567⟩,
  ⟨106, 84, 89, 1020359, 1022567⟩,
  ⟨102, 84, 89, 1025359, 1027567⟩,
  ⟨114, 84, 89, 1031895, 1032567⟩,
  ⟨123, 84, 118, 4687, 5359⟩,
  ⟨124, 84, 118, 9687, 10359⟩,
  ⟨116, 84, 118, 17567, 19775⟩,
  ⟨129, 84, 118, 22567, 24775⟩,
  ⟨123, 84, 118, 1004687, 1005359⟩,
  ⟨124, 84, 118, 1009687, 1010359⟩,
  ⟨116, 84, 118, 1017567, 1019775⟩,
  ⟨97, 89, 90, 9181, 15901⟩,
  ⟨97, 89, 90, 1009181, 1015901⟩,
  ⟨98, 89, 92, 14181, 20901⟩,
  ⟨98, 89, 92, 1014181, 1020901⟩,
  ⟨99, 89, 84, 24582, 25254⟩,
  ⟨100, 89, 84, 29582, 30254⟩,
  ⟨111, 89, 84, 34582, 36790⟩,
  ⟨107, 89, 84, 44582, 46790⟩,
  ⟨103, 89, 84, 49582, 51790⟩,
  ⟨115, 89, 84, 55606, 56790⟩,
  ⟨113, 89, 84, 60606, 61278⟩,
  ⟨109, 89, 84, 66630, 67814⟩,
  ⟨105, 89, 84, 71630, 72814⟩,
  ⟨101, 89, 84, 91646, 92830⟩,
  ⟨108, 89, 84, 116766, 117438⟩,
  ⟨104, 89, 84, 121766, 122438⟩,
  ⟨99, 89, 84, 1024582, 1025254⟩,
  ⟨100, 89, 84, 1029582, 1030254⟩,
  ⟨111, 89, 84, 1034582, 1036790⟩,
  ⟨107, 89, 84, 1044582, 1046790⟩,
  ⟨103, 89, 84, 1049582, 1051790⟩,
  ⟨115, 89, 84, 1055606, 1056790⟩,
  ⟨113, 89, 84, 1060606, 1061278⟩,
  ⟨109, 89, 84, 1066630, 1067814⟩,
  ⟨105, 89, 84, 1071630, 1072814⟩,
  ⟨101, 89, 84, 1091646, 1092830⟩,
  ⟨110, 89, 93, 20717, 22925⟩,
  ⟨106, 89, 93, 25717, 27925⟩,
  ⟨102, 89, 93, 30717, 32925⟩,
  ⟨114, 89, 93, 35717, 36389⟩,
  ⟨110, 89, 93, 1020717, 1022925⟩,
  ⟨106, 89, 93, 1025717, 1027925⟩,
  ⟨102, 89, 93, 1030717, 1032925⟩,
  ⟨114, 89, 93, 1035717, 1036389⟩,
  ⟨102, 93, 94, 36075, 38283⟩,
  ⟨102, 93, 94, 1036075, 1038283⟩,
  ⟨111, 93, 89, 29224, 31432⟩,
  ⟨107, 93, 89, 39224, 41432⟩,
  ⟨103, 93, 89, 44224, 46432⟩,
  ⟨115, 93, 89, 51272, 52456⟩,
  ⟨113, 93, 89, 56784, 57456⟩,
  ⟨109, 93, 89, 62296, 63480⟩,
  ⟨105, 93, 89, 67296, 68480⟩,
  ⟨108, 93, 89, 112944, 113616⟩,
  ⟨104, 93, 89, 117944, 118616⟩,
  ⟨111, 93, 89, 1029224, 1031432⟩,
  ⟨107, 93, 89, 1039224, 1041432⟩,
  ⟨103, 93, 89, 1044224, 1046432⟩,
  ⟨115, 93, 89, 1051272, 1052456⟩,
  ⟨113, 93, 89, 1056784, 1057456⟩,
  ⟨109, 93, 89, 1062296, 1063480⟩,
  ⟨105, 93, 89, 1067296, 1068480⟩,
  ⟨110, 93, 97, 26075, 28283⟩,
  ⟨106, 93, 97, 31075, 33283⟩,
  ⟨114, 93, 97, 39539, 40211⟩,
  ⟨110, 93, 97, 1026075, 1028283⟩,
  ⟨106, 93, 97, 1031075, 1033283⟩,
  ⟨114, 93, 97, 1039539, 1040211⟩,
  ⟨106, 97, 98, 36433, 38641⟩,
  ⟨106, 97, 98, 1036433, 1038641⟩,
  ⟨111, 97, 93, 23866, 26074⟩,
  ⟨107, 97, 93, 33866, 36074⟩,
  ⟨115, 97, 93, 46938, 48122⟩,
  ⟨113, 97, 93, 52962, 53634⟩,
  ⟨109, 97, 93, 57962, 59146⟩,
  ⟨108, 97, 93, 109122, 109794⟩,
  ⟨111, 97, 93, 1023866, 1026074⟩,
  ⟨107, 97, 93, 1033866, 1036074⟩,
  ⟨115, 97, 93, 1046938, 1048122⟩,
  ⟨113, 97, 93, 1052962, 1053634⟩,
  ⟨109, 97, 93, 1057962, 1059146⟩,
  ⟨110, 97, 101, 31433, 33641⟩,
  ⟨114, 97, 101, 43361, 44033⟩,
  ⟨110, 97, 101, 1031433, 1033641⟩,
  ⟨114, 97, 101, 1043361, 1044033⟩,
  ⟨112, 101, 103, 8281, 12537⟩,
  ⟨110, 101, 103, 36791, 38999⟩,
  ⟨114, 101, 103, 47183, 47855⟩,
  ⟨112, 101, 103, 1008281, 1012537⟩,
  ⟨110, 101, 103, 1036791, 1038999⟩,
  ⟨114, 101, 103, 1047183, 1047855⟩,
  ⟨111, 101, 97, 18508, 20716⟩,
  ⟨115, 101, 97, 42604, 43788⟩,
  ⟨113, 101, 97, 49140, 49812⟩,
  ⟨111, 101, 97, 1018508, 1020716⟩,
  ⟨115, 101, 97, 1042604, 1043788⟩,
  ⟨113, 101, 97, 1049140, 1049812⟩,
  ⟨116, 106, 107, 38999, 41207⟩,
  ⟨116, 106, 107, 1038999, 1041207⟩,
  ⟨117, 106, 110, 23508, 25716⟩,
  ⟨119, 106, 110, 63644, 64828⟩,
  ⟨118, 106, 110, 90692, 91364⟩,
  ⟨117, 106, 110, 1023508, 1025716⟩,
  ⟨119, 106, 110, 1063644, 1064828⟩,
  ⟨116, 110, 106, 33641, 35849⟩,
  ⟨116, 110, 106, 1033641, 1035849⟩,
  ⟨117, 110, 114, 28866, 31074⟩,
  ⟨121, 110, 114, 33866, 46026⟩,
  ⟨119, 110, 114, 67978, 69162⟩,
  ⟨122, 110, 114, 72978, 74162⟩,
  ⟨118, 110, 114, 94514, 95186⟩,
  ⟨120, 110, 114, 99514, 101722⟩,
  ⟨121, 110, 114, 533866, 546026⟩,
  ⟨117, 110, 114, 1028866, 1031074⟩,
  ⟨121, 110, 114, 1033866, 1046026⟩,
  ⟨119, 110, 114, 1067978, 1069162⟩,
  ⟨122, 110, 114, 1072978, 1074162⟩,
  ⟨121, 110, 114, 1533866, 1546026⟩,
  ⟨123, 114, 115, 12331, 19051⟩,
  ⟨123, 114, 115, 1012331, 1019051⟩,
  ⟨124, 114, 117, 17331, 24051⟩,
  ⟨124, 114, 117, 1017331, 1024051⟩,
  ⟨116, 114, 110, 28283, 30491⟩,
  ⟨116, 114, 110, 1028283, 1030491⟩,
  ⟨126, 114, 118, 15760, 16432⟩,
  ⟨117, 114, 118, 34224, 36432⟩,
  ⟨121, 114, 118, 49176, 61336⟩,
  ⟨119, 114, 118, 72312, 73496⟩,
  ⟨122, 114, 118, 77312, 78496⟩,
  ⟨127, 114, 118, 82312, 83496⟩,
  ⟨118, 114, 118, 98336, 99008⟩,
  ⟨120, 114, 118, 104872, 107080⟩,
  ⟨121, 114, 118, 549176, 561336⟩,
  ⟨125, 114, 118, 572824, 573496⟩,
  ⟨126, 114, 118, 1015760, 1016432⟩,
  ⟨117, 114, 118, 1034224, 1036432⟩,
  ⟨121, 114, 118, 1049176, 1061336⟩,
  ⟨119, 114, 118, 1072312, 1073496⟩,
  ⟨122, 114, 118, 1077312, 1078496⟩,
  ⟨127, 114, 118, 1082312, 1083496⟩,
  ⟨121, 114, 118, 1549176, 1561336⟩
]
def windows6 : List AutoTSN.Window := [
  ⟨125, 114, 118, 1572824, 1573496⟩,
  ⟨129, 118, 119, 27925, 30133⟩,
  ⟨130, 118, 84, 6233, 8441⟩,
  ⟨126, 118, 84, 19582, 20254⟩,
  ⟨117, 118, 84, 39582, 41790⟩,
  ⟨121, 118, 84, 64486, 76646⟩,
  ⟨119, 118, 84, 76646, 77830⟩,
  ⟨122, 118, 84, 81646, 82830⟩,
  ⟨127, 118, 84, 86646, 87830⟩,
  ⟨131, 118, 84, 96646, 97830⟩,
  ⟨118, 118, 84, 102158, 102830⟩,
  ⟨120, 118, 84, 110230, 112438⟩,
  ⟨128, 118, 84, 125230, 127438⟩,
  ⟨121, 118, 84, 564486, 576646⟩,
  ⟨125, 118, 84, 576646, 577318⟩,
  ⟨130, 118, 84, 1006233, 1008441⟩,
  ⟨126, 118, 84, 1019582, 1020254⟩,
  ⟨117, 118, 84, 1039582, 1041790⟩,
  ⟨121, 118, 84, 1064486, 1076646⟩,
  ⟨119, 118, 84, 1076646, 1077830⟩,
  ⟨122, 118, 84, 1081646, 1082830⟩,
  ⟨127, 118, 84, 1086646, 1087830⟩,
  ⟨131, 118, 84, 1096646, 1097830⟩,
  ⟨121, 118, 84, 1564486, 1576646⟩,
  ⟨125, 118, 84, 1576646, 1577318⟩,
  ⟨123, 118, 114, 8509, 9181⟩,
  ⟨124, 118, 114, 13509, 14181⟩,
  ⟨116, 118, 114, 22925, 25133⟩,
  ⟨123, 118, 114, 1008509, 1009181⟩,
  ⟨124, 118, 114, 1013509, 1014181⟩,
  ⟨116, 118, 114, 1022925, 1025133⟩,
  ⟨104, 95, 93, 108184, 114904⟩,
  ⟨108, 99, 97, 99362, 106082⟩,
  ⟨118, 108, 106, 80932, 87652⟩,
  ⟨120, 112, 110, 94281, 96489⟩,
  ⟨136, 128, 127, 112515, 114723⟩,
  ⟨138, 130, 127, 102515, 104723⟩,
  ⟨138, 130, 127, 1102515, 1104723⟩,
  ⟨152, 140, 139, 1000, 5256⟩,
  ⟨152, 140, 139, 1001000, 1005256⟩,
  ⟨165, 150, 148, 5575, 17735⟩,
  ⟨165, 150, 148, 505575, 517735⟩,
  ⟨165, 150, 148, 1005575, 1017735⟩,
  ⟨165, 150, 148, 1505575, 1517735⟩,
  ⟨168, 154, 153, 33045, 45205⟩,
  ⟨168, 154, 153, 533045, 545205⟩,
  ⟨168, 154, 153, 1033045, 1045205⟩,
  ⟨168, 154, 153, 1533045, 1545205⟩,
  ⟨143, 132, 131, 54349, 56557⟩,
  ⟨140, 132, 131, 56557, 57229⟩,
  ⟨140, 132, 131, 306557, 307229⟩,
  ⟨140, 132, 131, 556557, 557229⟩,
  ⟨140, 132, 131, 806557, 807229⟩,
  ⟨143, 132, 131, 1054349, 1056557⟩,
  ⟨140, 132, 131, 1056557, 1057229⟩,
  ⟨140, 132, 131, 1306557, 1307229⟩,
  ⟨140, 132, 131, 1556557, 1557229⟩,
  ⟨140, 132, 131, 1806557, 1807229⟩,
  ⟨148, 136, 135, 37967, 40175⟩,
  ⟨145, 136, 135, 40175, 40847⟩,
  ⟨145, 136, 135, 290175, 290847⟩,
  ⟨145, 136, 135, 540175, 540847⟩,
  ⟨145, 136, 135, 790175, 790847⟩,
  ⟨148, 136, 135, 1037967, 1040175⟩,
  ⟨145, 136, 135, 1040175, 1040847⟩,
  ⟨145, 136, 135, 1290175, 1290847⟩,
  ⟨145, 136, 135, 1540175, 1540847⟩,
  ⟨145, 136, 135, 1790175, 1790847⟩,
  ⟨159, 145, 144, 66441, 68649⟩,
  ⟨156, 145, 144, 68649, 69321⟩,
  ⟨156, 145, 144, 318649, 319321⟩,
  ⟨156, 145, 144, 568649, 569321⟩,
  ⟨156, 145, 144, 818649, 819321⟩,
  ⟨159, 145, 144, 1066441, 1068649⟩,
  ⟨156, 145, 144, 1068649, 1069321⟩,
  ⟨156, 145, 144, 1318649, 1319321⟩,
  ⟨156, 145, 144, 1568649, 1569321⟩,
  ⟨156, 145, 144, 1818649, 1819321⟩,
  ⟨141, 133, 131, 1000, 7720⟩,
  ⟨141, 133, 131, 251000, 257720⟩,
  ⟨141, 133, 131, 501000, 507720⟩,
  ⟨141, 133, 131, 751000, 757720⟩,
  ⟨141, 133, 131, 1001000, 1007720⟩,
  ⟨141, 133, 131, 1251000, 1257720⟩,
  ⟨141, 133, 131, 1501000, 1507720⟩,
  ⟨141, 133, 131, 1751000, 1757720⟩,
  ⟨146, 137, 135, 1000, 7720⟩,
  ⟨146, 137, 135, 251000, 257720⟩,
  ⟨146, 137, 135, 501000, 507720⟩,
  ⟨146, 137, 135, 751000, 757720⟩,
  ⟨146, 137, 135, 1001000, 1007720⟩,
  ⟨146, 137, 135, 1251000, 1257720⟩,
  ⟨146, 137, 135, 1501000, 1507720⟩,
  ⟨146, 137, 135, 1751000, 1757720⟩,
  ⟨157, 146, 144, 1000, 7720⟩,
  ⟨157, 146, 144, 251000, 257720⟩,
  ⟨157, 146, 144, 501000, 507720⟩,
  ⟨157, 146, 144, 751000, 757720⟩,
  ⟨157, 146, 144, 1001000, 1007720⟩,
  ⟨157, 146, 144, 1251000, 1257720⟩,
  ⟨157, 146, 144, 1501000, 1507720⟩,
  ⟨157, 146, 144, 1751000, 1757720⟩,
  ⟨163, 149, 148, 1000, 7720⟩,
  ⟨163, 149, 148, 501000, 507720⟩,
  ⟨163, 149, 148, 1001000, 1007720⟩,
  ⟨163, 149, 148, 1501000, 1507720⟩,
  ⟨164, 152, 148, 6000, 12720⟩,
  ⟨164, 152, 148, 506000, 512720⟩,
  ⟨164, 152, 148, 1006000, 1012720⟩,
  ⟨164, 152, 148, 1506000, 1512720⟩,
  ⟨172, 158, 157, 565940, 572660⟩,
  ⟨172, 158, 157, 1565940, 1572660⟩,
  ⟨173, 160, 157, 18644, 25364⟩,
  ⟨173, 160, 157, 1018644, 1025364⟩,
  ⟨178, 126, 122, 1000, 3208⟩,
  ⟨366, 126, 122, 3208, 11368⟩,
  ⟨176, 125, 122, 128872, 130056⟩,
  ⟨139, 129, 127, 45060, 56900⟩,
  ⟨139, 129, 127, 1045060, 1056900⟩,
  ⟨144, 134, 131, 28678, 40518⟩,
  ⟨144, 134, 131, 1028678, 1040518⟩,
  ⟨149, 138, 135, 19344, 31184⟩,
  ⟨149, 138, 135, 1019344, 1031184⟩,
  ⟨155, 142, 139, 10010, 21850⟩,
  ⟨155, 142, 139, 1010010, 1021850⟩,
  ⟨160, 147, 144, 47818, 59658⟩,
  ⟨160, 147, 144, 1047818, 1059658⟩,
  ⟨166, 151, 148, 57152, 68992⟩,
  ⟨166, 151, 148, 1057152, 1068992⟩,
  ⟨169, 156, 153, 74558, 86398⟩,
  ⟨169, 156, 153, 1074558, 1086398⟩,
  ⟨174, 159, 157, 83892, 95732⟩,
  ⟨174, 159, 157, 1083892, 1095732⟩,
  ⟨153, 143, 139, 1000, 7720⟩,
  ⟨153, 143, 139, 1001000, 1007720⟩,
  ⟨161, 123, 122, 1000, 1672⟩,
  ⟨150, 123, 122, 1672, 3880⟩,
  ⟨162, 123, 122, 6000, 6672⟩,
  ⟨137, 123, 122, 6672, 8880⟩,
  ⟨177, 123, 122, 11672, 15928⟩,
  ⟨171, 123, 122, 15928, 16600⟩,
  ⟨158, 123, 122, 19464, 21672⟩,
  ⟨147, 123, 122, 21672, 23880⟩,
  ⟨170, 123, 122, 26000, 26672⟩,
  ⟨142, 123, 122, 26672, 28880⟩,
  ⟨175, 123, 122, 28880, 37040⟩,
  ⟨161, 123, 122, 501000, 501672⟩,
  ⟨367, 123, 122, 501672, 503880⟩,
  ⟨162, 123, 122, 506000, 506672⟩,
  ⟨364, 123, 122, 996744, 1001000⟩,
  ⟨161, 123, 122, 1001000, 1001672⟩,
  ⟨150, 123, 122, 1001672, 1003880⟩,
  ⟨162, 123, 122, 1006000, 1006672⟩,
  ⟨171, 123, 122, 1015928, 1016600⟩,
  ⟨158, 123, 122, 1019464, 1021672⟩,
  ⟨147, 123, 122, 1021672, 1023880⟩,
  ⟨170, 123, 122, 1026000, 1026672⟩,
  ⟨142, 123, 122, 1026672, 1028880⟩,
  ⟨161, 123, 122, 1501000, 1501672⟩,
  ⟨367, 123, 122, 1501672, 1503880⟩,
  ⟨162, 123, 122, 1506000, 1506672⟩,
  ⟨151, 141, 139, 10561, 12769⟩,
  ⟨151, 141, 139, 1010561, 1012769⟩,
  ⟨154, 124, 122, 8304, 15024⟩,
  ⟨154, 124, 122, 1008304, 1015024⟩,
  ⟨366, 122, 326, 14383, 15199⟩,
  ⟨367, 122, 326, 506895, 507116⟩,
  ⟨364, 122, 326, 1004015, 1004441⟩,
  ⟨367, 122, 326, 1506895, 1507116⟩,
  ⟨177, 122, 126, 18943, 23199⟩,
  ⟨165, 122, 126, 66690, 78850⟩,
  ⟨168, 122, 126, 78850, 91010⟩,
  ⟨165, 122, 126, 566690, 578850⟩,
  ⟨168, 122, 126, 578850, 591010⟩,
  ⟨165, 122, 126, 1066690, 1078850⟩,
  ⟨168, 122, 126, 1078850, 1091010⟩,
  ⟨165, 122, 126, 1566690, 1578850⟩,
  ⟨168, 122, 126, 1578850, 1591010⟩,
  ⟨175, 122, 125, 40055, 48215⟩,
  ⟨178, 122, 123, 6223, 8431⟩,
  ⟨365, 122, 123, 14926, 17134⟩,
  ⟨163, 122, 123, 22226, 22898⟩,
  ⟨164, 122, 123, 27226, 27898⟩,
  ⟨173, 122, 123, 32226, 32898⟩,
  ⟨151, 122, 123, 37226, 39434⟩,
  ⟨155, 122, 123, 42226, 43410⟩,
  ⟨149, 122, 123, 47226, 48410⟩,
  ⟨144, 122, 123, 52226, 53410⟩,
  ⟨148, 122, 123, 59274, 61482⟩,
  ⟨139, 122, 123, 64274, 65458⟩,
  ⟨143, 122, 123, 70298, 72506⟩,
  ⟨160, 122, 123, 80034, 81218⟩,
  ⟨166, 122, 123, 85034, 86218⟩,
  ⟨159, 122, 123, 93106, 95314⟩,
  ⟨169, 122, 123, 98106, 99290⟩,
  ⟨174, 122, 123, 103106, 104290⟩,
  ⟨363, 122, 123, 108106, 110314⟩,
  ⟨138, 122, 123, 113106, 115314⟩,
  ⟨167, 122, 123, 118106, 120314⟩,
  ⟨136, 122, 123, 123106, 125314⟩
]
def windows7 : List AutoTSN.Window := [
  ⟨176, 122, 123, 133106, 134290⟩,
  ⟨163, 122, 123, 522226, 522898⟩,
  ⟨164, 122, 123, 527226, 527898⟩,
  ⟨172, 122, 123, 579522, 580194⟩,
  ⟨163, 122, 123, 1022226, 1022898⟩,
  ⟨164, 122, 123, 1027226, 1027898⟩,
  ⟨173, 122, 123, 1032226, 1032898⟩,
  ⟨151, 122, 123, 1037226, 1039434⟩,
  ⟨155, 122, 123, 1042226, 1043410⟩,
  ⟨149, 122, 123, 1047226, 1048410⟩,
  ⟨144, 122, 123, 1052226, 1053410⟩,
  ⟨148, 122, 123, 1059274, 1061482⟩,
  ⟨139, 122, 123, 1064274, 1065458⟩,
  ⟨143, 122, 123, 1070298, 1072506⟩,
  ⟨160, 122, 123, 1080034, 1081218⟩,
  ⟨166, 122, 123, 1085034, 1086218⟩,
  ⟨159, 122, 123, 1093106, 1095314⟩,
  ⟨169, 122, 123, 1098106, 1099290⟩,
  ⟨174, 122, 123, 1103106, 1104290⟩,
  ⟨363, 122, 123, 1108106, 1110314⟩,
  ⟨138, 122, 123, 1113106, 1115314⟩,
  ⟨163, 122, 123, 1522226, 1522898⟩,
  ⟨164, 122, 123, 1527226, 1527898⟩,
  ⟨172, 122, 123, 1579522, 1580194⟩,
  ⟨153, 122, 124, 26048, 32768⟩,
  ⟨153, 122, 124, 1026048, 1032768⟩,
  ⟨150, 122, 127, 6895, 9103⟩,
  ⟨137, 122, 127, 11895, 14103⟩,
  ⟨154, 122, 127, 18039, 18711⟩,
  ⟨147, 122, 127, 26895, 29103⟩,
  ⟨142, 122, 127, 31895, 34103⟩,
  ⟨150, 122, 127, 1006895, 1009103⟩,
  ⟨154, 122, 127, 1018039, 1018711⟩,
  ⟨147, 122, 127, 1026895, 1029103⟩,
  ⟨142, 122, 127, 1031895, 1034103⟩,
  ⟨161, 122, 157, 4687, 5359⟩,
  ⟨162, 122, 157, 9687, 10359⟩,
  ⟨171, 122, 157, 19615, 20287⟩,
  ⟨158, 122, 157, 24687, 26895⟩,
  ⟨170, 122, 157, 29687, 30359⟩,
  ⟨161, 122, 157, 504687, 505359⟩,
  ⟨162, 122, 157, 509687, 510359⟩,
  ⟨161, 122, 157, 1004687, 1005359⟩,
  ⟨162, 122, 157, 1009687, 1010359⟩,
  ⟨171, 122, 157, 1019615, 1020287⟩,
  ⟨158, 122, 157, 1024687, 1026895⟩,
  ⟨170, 122, 157, 1029687, 1030359⟩,
  ⟨161, 122, 157, 1504687, 1505359⟩,
  ⟨162, 122, 157, 1509687, 1510359⟩,
  ⟨137, 127, 128, 17253, 19461⟩,
  ⟨153, 127, 122, 22226, 22898⟩,
  ⟨151, 127, 122, 31868, 34076⟩,
  ⟨155, 127, 122, 37892, 39076⟩,
  ⟨149, 127, 122, 42892, 44076⟩,
  ⟨144, 127, 122, 47892, 49076⟩,
  ⟨148, 127, 122, 53916, 56124⟩,
  ⟨139, 127, 122, 59940, 61124⟩,
  ⟨143, 127, 122, 64940, 67148⟩,
  ⟨138, 127, 122, 107748, 109956⟩,
  ⟨136, 127, 122, 117748, 119956⟩,
  ⟨153, 127, 122, 1022226, 1022898⟩,
  ⟨151, 127, 122, 1031868, 1034076⟩,
  ⟨155, 127, 122, 1037892, 1039076⟩,
  ⟨149, 127, 122, 1042892, 1044076⟩,
  ⟨144, 127, 122, 1047892, 1049076⟩,
  ⟨148, 127, 122, 1053916, 1056124⟩,
  ⟨139, 127, 122, 1059940, 1061124⟩,
  ⟨143, 127, 122, 1064940, 1067148⟩,
  ⟨138, 127, 122, 1107748, 1109956⟩,
  ⟨150, 127, 131, 12253, 14461⟩,
  ⟨154, 127, 131, 21861, 22533⟩,
  ⟨147, 127, 131, 32253, 34461⟩,
  ⟨142, 127, 131, 37253, 39461⟩,
  ⟨150, 127, 131, 1012253, 1014461⟩,
  ⟨154, 127, 131, 1021861, 1022533⟩,
  ⟨147, 127, 131, 1032253, 1034461⟩,
  ⟨142, 127, 131, 1037253, 1039461⟩,
  ⟨141, 131, 132, 10760, 11432⟩,
  ⟨142, 131, 132, 42611, 44819⟩,
  ⟨141, 131, 132, 260760, 261432⟩,
  ⟨141, 131, 132, 510760, 511432⟩,
  ⟨141, 131, 132, 760760, 761432⟩,
  ⟨141, 131, 132, 1010760, 1011432⟩,
  ⟨142, 131, 132, 1042611, 1044819⟩,
  ⟨141, 131, 132, 1260760, 1261432⟩,
  ⟨141, 131, 132, 1510760, 1511432⟩,
  ⟨141, 131, 132, 1760760, 1761432⟩,
  ⟨140, 131, 133, 60254, 66974⟩,
  ⟨140, 131, 133, 310254, 316974⟩,
  ⟨140, 131, 133, 560254, 566974⟩,
  ⟨140, 131, 133, 810254, 816974⟩,
  ⟨140, 131, 133, 1060254, 1066974⟩,
  ⟨140, 131, 133, 1310254, 1316974⟩,
  ⟨140, 131, 133, 1560254, 1566974⟩,
  ⟨140, 131, 133, 1810254, 1816974⟩,
  ⟨153, 131, 127, 18404, 19076⟩,
  ⟨151, 131, 127, 26510, 28718⟩,
  ⟨155, 131, 127, 33558, 34742⟩,
  ⟨149, 131, 127, 38558, 39742⟩,
  ⟨144, 131, 127, 43558, 44742⟩,
  ⟨148, 131, 127, 48558, 50766⟩,
  ⟨143, 131, 127, 59582, 61790⟩,
  ⟨153, 131, 127, 1018404, 1019076⟩,
  ⟨151, 131, 127, 1026510, 1028718⟩,
  ⟨155, 131, 127, 1033558, 1034742⟩,
  ⟨149, 131, 127, 1038558, 1039742⟩,
  ⟨144, 131, 127, 1043558, 1044742⟩,
  ⟨148, 131, 127, 1048558, 1050766⟩,
  ⟨143, 131, 127, 1059582, 1061790⟩,
  ⟨150, 131, 135, 17611, 19819⟩,
  ⟨154, 131, 135, 25683, 26355⟩,
  ⟨147, 131, 135, 37611, 39819⟩,
  ⟨150, 131, 135, 1017611, 1019819⟩,
  ⟨154, 131, 135, 1025683, 1026355⟩,
  ⟨147, 131, 135, 1037611, 1039819⟩,
  ⟨146, 135, 136, 10760, 11432⟩,
  ⟨147, 135, 136, 42969, 45177⟩,
  ⟨146, 135, 136, 260760, 261432⟩,
  ⟨146, 135, 136, 510760, 511432⟩,
  ⟨146, 135, 136, 760760, 761432⟩,
  ⟨146, 135, 136, 1010760, 1011432⟩,
  ⟨147, 135, 136, 1042969, 1045177⟩,
  ⟨146, 135, 136, 1260760, 1261432⟩,
  ⟨146, 135, 136, 1510760, 1511432⟩,
  ⟨146, 135, 136, 1760760, 1761432⟩,
  ⟨145, 135, 137, 43872, 50592⟩,
  ⟨145, 135, 137, 293872, 300592⟩,
  ⟨145, 135, 137, 543872, 550592⟩,
  ⟨145, 135, 137, 793872, 800592⟩,
  ⟨145, 135, 137, 1043872, 1050592⟩,
  ⟨145, 135, 137, 1293872, 1300592⟩,
  ⟨145, 135, 137, 1543872, 1550592⟩,
  ⟨145, 135, 137, 1793872, 1800592⟩,
  ⟨153, 135, 131, 14582, 15254⟩,
  ⟨151, 135, 131, 21152, 23360⟩,
  ⟨155, 135, 131, 29224, 30408⟩,
  ⟨149, 135, 131, 34224, 35408⟩,
  ⟨148, 135, 131, 43200, 45408⟩,
  ⟨153, 135, 131, 1014582, 1015254⟩,
  ⟨151, 135, 131, 1021152, 1023360⟩,
  ⟨155, 135, 131, 1029224, 1030408⟩,
  ⟨149, 135, 131, 1034224, 1035408⟩,
  ⟨148, 135, 131, 1043200, 1045408⟩,
  ⟨150, 135, 139, 22969, 25177⟩,
  ⟨154, 135, 139, 29505, 30177⟩,
  ⟨150, 135, 139, 1022969, 1025177⟩,
  ⟨154, 135, 139, 1029505, 1030177⟩,
  ⟨152, 139, 141, 8281, 12537⟩,
  ⟨150, 139, 141, 28327, 30535⟩,
  ⟨154, 139, 141, 33327, 33999⟩,
  ⟨152, 139, 141, 1008281, 1012537⟩,
  ⟨150, 139, 141, 1028327, 1030535⟩,
  ⟨154, 139, 141, 1033327, 1033999⟩,
  ⟨153, 139, 135, 10760, 11432⟩,
  ⟨151, 139, 135, 15794, 18002⟩,
  ⟨155, 139, 135, 24890, 26074⟩,
  ⟨153, 139, 135, 1010760, 1011432⟩,
  ⟨151, 139, 135, 1015794, 1018002⟩,
  ⟨155, 139, 135, 1024890, 1026074⟩,
  ⟨157, 144, 145, 10760, 11432⟩,
  ⟨158, 144, 145, 46119, 48327⟩,
  ⟨157, 144, 145, 260760, 261432⟩,
  ⟨157, 144, 145, 510760, 511432⟩,
  ⟨157, 144, 145, 760760, 761432⟩,
  ⟨157, 144, 145, 1010760, 1011432⟩,
  ⟨158, 144, 145, 1046119, 1048327⟩,
  ⟨157, 144, 145, 1260760, 1261432⟩,
  ⟨157, 144, 145, 1510760, 1511432⟩,
  ⟨157, 144, 145, 1760760, 1761432⟩,
  ⟨156, 144, 146, 72346, 79066⟩,
  ⟨156, 144, 146, 322346, 329066⟩,
  ⟨156, 144, 146, 572346, 579066⟩,
  ⟨156, 144, 146, 822346, 829066⟩,
  ⟨156, 144, 146, 1072346, 1079066⟩,
  ⟨156, 144, 146, 1322346, 1329066⟩,
  ⟨156, 144, 146, 1572346, 1579066⟩,
  ⟨156, 144, 146, 1822346, 1829066⟩,
  ⟨160, 144, 148, 62698, 63882⟩,
  ⟨159, 144, 148, 71674, 73882⟩,
  ⟨160, 144, 148, 1062698, 1063882⟩,
  ⟨159, 144, 148, 1071674, 1073882⟩,
  ⟨161, 148, 149, 16153, 22873⟩,
  ⟨161, 148, 149, 516153, 522873⟩,
  ⟨161, 148, 149, 1016153, 1022873⟩,
  ⟨161, 148, 149, 1516153, 1522873⟩,
  ⟨162, 148, 152, 21153, 27873⟩,
  ⟨162, 148, 152, 521153, 527873⟩,
  ⟨162, 148, 152, 1021153, 1027873⟩,
  ⟨162, 148, 152, 1521153, 1527873⟩,
  ⟨158, 148, 144, 40761, 42969⟩,
  ⟨158, 148, 144, 1040761, 1042969⟩,
  ⟨163, 148, 153, 10760, 11432⟩,
  ⟨164, 148, 153, 15760, 16432⟩,
  ⟨165, 148, 153, 20760, 32920⟩,
  ⟨160, 148, 153, 67032, 68216⟩,
  ⟨166, 148, 153, 72032, 73216⟩,
  ⟨159, 148, 153, 77032, 79240⟩,
  ⟨163, 148, 153, 510760, 511432⟩,
  ⟨164, 148, 153, 515760, 516432⟩,
  ⟨165, 148, 153, 520760, 532920⟩
]
def windows8 : List AutoTSN.Window := [
  ⟨163, 148, 153, 1010760, 1011432⟩,
  ⟨164, 148, 153, 1015760, 1016432⟩,
  ⟨165, 148, 153, 1020760, 1032920⟩,
  ⟨160, 148, 153, 1067032, 1068216⟩,
  ⟨166, 148, 153, 1072032, 1073216⟩,
  ⟨159, 148, 153, 1077032, 1079240⟩,
  ⟨163, 148, 153, 1510760, 1511432⟩,
  ⟨164, 148, 153, 1515760, 1516432⟩,
  ⟨165, 148, 153, 1520760, 1532920⟩,
  ⟨161, 153, 148, 12331, 13003⟩,
  ⟨162, 153, 148, 17331, 18003⟩,
  ⟨158, 153, 148, 35403, 37611⟩,
  ⟨161, 153, 148, 512331, 513003⟩,
  ⟨162, 153, 148, 517331, 518003⟩,
  ⟨161, 153, 148, 1012331, 1013003⟩,
  ⟨162, 153, 148, 1017331, 1018003⟩,
  ⟨158, 153, 148, 1035403, 1037611⟩,
  ⟨161, 153, 148, 1512331, 1513003⟩,
  ⟨162, 153, 148, 1517331, 1518003⟩,
  ⟨163, 153, 157, 14582, 15254⟩,
  ⟨164, 153, 157, 19582, 20254⟩,
  ⟨165, 153, 157, 36070, 48230⟩,
  ⟨168, 153, 157, 48230, 60390⟩,
  ⟨160, 153, 157, 71366, 72550⟩,
  ⟨166, 153, 157, 76366, 77550⟩,
  ⟨159, 153, 157, 82390, 84598⟩,
  ⟨169, 153, 157, 89438, 90622⟩,
  ⟨167, 153, 157, 107390, 109598⟩,
  ⟨163, 153, 157, 514582, 515254⟩,
  ⟨164, 153, 157, 519582, 520254⟩,
  ⟨165, 153, 157, 536070, 548230⟩,
  ⟨168, 153, 157, 548230, 560390⟩,
  ⟨163, 153, 157, 1014582, 1015254⟩,
  ⟨164, 153, 157, 1019582, 1020254⟩,
  ⟨165, 153, 157, 1036070, 1048230⟩,
  ⟨168, 153, 157, 1048230, 1060390⟩,
  ⟨160, 153, 157, 1071366, 1072550⟩,
  ⟨166, 153, 157, 1076366, 1077550⟩,
  ⟨159, 153, 157, 1082390, 1084598⟩,
  ⟨169, 153, 157, 1089438, 1090622⟩,
  ⟨163, 153, 157, 1514582, 1515254⟩,
  ⟨164, 153, 157, 1519582, 1520254⟩,
  ⟨165, 153, 157, 1536070, 1548230⟩,
  ⟨168, 153, 157, 1548230, 1560390⟩,
  ⟨170, 157, 158, 33509, 40229⟩,
  ⟨170, 157, 158, 1033509, 1040229⟩,
  ⟨171, 157, 160, 23437, 30157⟩,
  ⟨171, 157, 160, 1023437, 1030157⟩,
  ⟨163, 157, 122, 18404, 19076⟩,
  ⟨164, 157, 122, 23404, 24076⟩,
  ⟨173, 157, 122, 28404, 29076⟩,
  ⟨165, 157, 122, 51380, 63540⟩,
  ⟨168, 157, 122, 63540, 75700⟩,
  ⟨160, 157, 122, 75700, 76884⟩,
  ⟨166, 157, 122, 80700, 81884⟩,
  ⟨159, 157, 122, 87748, 89956⟩,
  ⟨169, 157, 122, 93772, 94956⟩,
  ⟨174, 157, 122, 98772, 99956⟩,
  ⟨167, 157, 122, 112748, 114956⟩,
  ⟨163, 157, 122, 518404, 519076⟩,
  ⟨164, 157, 122, 523404, 524076⟩,
  ⟨165, 157, 122, 551380, 563540⟩,
  ⟨168, 157, 122, 563540, 575700⟩,
  ⟨172, 157, 122, 575700, 576372⟩,
  ⟨163, 157, 122, 1018404, 1019076⟩,
  ⟨164, 157, 122, 1023404, 1024076⟩,
  ⟨173, 157, 122, 1028404, 1029076⟩,
  ⟨165, 157, 122, 1051380, 1063540⟩,
  ⟨168, 157, 122, 1063540, 1075700⟩,
  ⟨160, 157, 122, 1075700, 1076884⟩,
  ⟨166, 157, 122, 1080700, 1081884⟩,
  ⟨159, 157, 122, 1087748, 1089956⟩,
  ⟨169, 157, 122, 1093772, 1094956⟩,
  ⟨174, 157, 122, 1098772, 1099956⟩,
  ⟨163, 157, 122, 1518404, 1519076⟩,
  ⟨164, 157, 122, 1523404, 1524076⟩,
  ⟨165, 157, 122, 1551380, 1563540⟩,
  ⟨168, 157, 122, 1563540, 1575700⟩,
  ⟨172, 157, 122, 1575700, 1576372⟩,
  ⟨161, 157, 153, 8509, 9181⟩,
  ⟨162, 157, 153, 13509, 14181⟩,
  ⟨158, 157, 153, 30045, 32253⟩,
  ⟨161, 157, 153, 508509, 509181⟩,
  ⟨162, 157, 153, 513509, 514181⟩,
  ⟨161, 157, 153, 1008509, 1009181⟩,
  ⟨162, 157, 153, 1013509, 1014181⟩,
  ⟨158, 157, 153, 1030045, 1032253⟩,
  ⟨161, 157, 153, 1508509, 1509181⟩,
  ⟨162, 157, 153, 1513509, 1514181⟩,
  ⟨167, 155, 153, 102157, 104365⟩,
  ⟨186, 171, 170, 1000, 5256⟩,
  ⟨186, 171, 170, 1001000, 1005256⟩,
  ⟨194, 177, 175, 34711, 46871⟩,
  ⟨194, 177, 175, 534711, 546871⟩,
  ⟨194, 177, 175, 1034711, 1046871⟩,
  ⟨194, 177, 175, 1534711, 1546871⟩,
  ⟨197, 181, 180, 7241, 19401⟩,
  ⟨197, 181, 180, 507241, 519401⟩,
  ⟨197, 181, 180, 1007241, 1019401⟩,
  ⟨197, 181, 180, 1507241, 1519401⟩,
  ⟨201, 185, 184, 1000, 5256⟩,
  ⟨201, 185, 184, 1001000, 1005256⟩,
  ⟨212, 195, 194, 62181, 74341⟩,
  ⟨212, 195, 194, 562181, 574341⟩,
  ⟨212, 195, 194, 1062181, 1074341⟩,
  ⟨212, 195, 194, 1562181, 1574341⟩,
  ⟨181, 167, 166, 582916, 589636⟩,
  ⟨181, 167, 166, 1582916, 1589636⟩,
  ⟨182, 169, 166, 18644, 25364⟩,
  ⟨182, 169, 166, 1018644, 1025364⟩,
  ⟨192, 176, 175, 1000, 7720⟩,
  ⟨192, 176, 175, 501000, 507720⟩,
  ⟨192, 176, 175, 1001000, 1007720⟩,
  ⟨192, 176, 175, 1501000, 1507720⟩,
  ⟨193, 179, 175, 6000, 12720⟩,
  ⟨193, 179, 175, 506000, 512720⟩,
  ⟨193, 179, 175, 1006000, 1012720⟩,
  ⟨193, 179, 175, 1506000, 1512720⟩,
  ⟨216, 199, 198, 595076, 601796⟩,
  ⟨216, 199, 198, 1595076, 1601796⟩,
  ⟨217, 201, 198, 28644, 35364⟩,
  ⟨217, 201, 198, 1028644, 1035364⟩,
  ⟨222, 165, 161, 1000, 3208⟩,
  ⟨370, 165, 161, 15116, 23276⟩,
  ⟨220, 164, 161, 123800, 124984⟩,
  ⟨183, 168, 166, 92796, 104636⟩,
  ⟨183, 168, 166, 1092796, 1104636⟩,
  ⟨189, 173, 170, 83462, 95302⟩,
  ⟨189, 173, 170, 1083462, 1095302⟩,
  ⟨195, 178, 175, 74128, 85968⟩,
  ⟨195, 178, 175, 1074128, 1085968⟩,
  ⟨198, 183, 180, 64794, 76634⟩,
  ⟨198, 183, 180, 1064794, 1076634⟩,
  ⟨204, 187, 184, 31546, 43386⟩,
  ⟨204, 187, 184, 1031546, 1043386⟩,
  ⟨210, 192, 189, 40880, 52720⟩,
  ⟨210, 192, 189, 1040880, 1052720⟩,
  ⟨213, 197, 194, 50214, 62054⟩,
  ⟨213, 197, 194, 1050214, 1062054⟩,
  ⟨218, 200, 198, 59548, 71388⟩,
  ⟨218, 200, 198, 1059548, 1071388⟩,
  ⟨187, 174, 170, 33102, 39822⟩,
  ⟨187, 174, 170, 1033102, 1039822⟩,
  ⟨202, 188, 184, 83610, 90330⟩,
  ⟨202, 188, 184, 1083610, 1090330⟩,
  ⟨190, 162, 161, 1000, 1672⟩,
  ⟨214, 162, 161, 1672, 2344⟩,
  ⟨191, 162, 161, 6000, 6672⟩,
  ⟨215, 162, 161, 6672, 7344⟩,
  ⟨179, 162, 161, 11000, 11672⟩,
  ⟨199, 162, 161, 11672, 13880⟩,
  ⟨180, 162, 161, 16000, 16672⟩,
  ⟨205, 162, 161, 16672, 18880⟩,
  ⟨184, 162, 161, 19464, 21672⟩,
  ⟨219, 162, 161, 21672, 29832⟩,
  ⟨221, 162, 161, 66506, 70762⟩,
  ⟨371, 162, 161, 70762, 72970⟩,
  ⟨190, 162, 161, 501000, 501672⟩,
  ⟨368, 162, 161, 501672, 505928⟩,
  ⟨191, 162, 161, 506000, 506672⟩,
  ⟨190, 162, 161, 1001000, 1001672⟩,
  ⟨214, 162, 161, 1001672, 1002344⟩,
  ⟨191, 162, 161, 1006000, 1006672⟩,
  ⟨215, 162, 161, 1006672, 1007344⟩,
  ⟨179, 162, 161, 1011000, 1011672⟩,
  ⟨199, 162, 161, 1011672, 1013880⟩,
  ⟨180, 162, 161, 1016000, 1016672⟩,
  ⟨205, 162, 161, 1016672, 1018880⟩,
  ⟨184, 162, 161, 1019464, 1021672⟩,
  ⟨371, 162, 161, 1070762, 1072970⟩,
  ⟨190, 162, 161, 1501000, 1501672⟩,
  ⟨191, 162, 161, 1506000, 1506672⟩,
  ⟨185, 172, 170, 42813, 45021⟩,
  ⟨185, 172, 170, 1042813, 1045021⟩,
  ⟨200, 186, 184, 22097, 24305⟩,
  ⟨200, 186, 184, 1022097, 1024305⟩,
  ⟨206, 190, 189, 32455, 34663⟩,
  ⟨207, 190, 189, 34663, 35847⟩,
  ⟨206, 190, 189, 1032455, 1034663⟩,
  ⟨207, 190, 189, 1034663, 1035847⟩,
  ⟨209, 193, 189, 36000, 42720⟩,
  ⟨209, 193, 189, 1036000, 1042720⟩,
  ⟨203, 163, 161, 20232, 26952⟩,
  ⟨188, 163, 161, 26952, 33672⟩,
  ⟨203, 163, 161, 1020232, 1026952⟩,
  ⟨188, 163, 161, 1026952, 1033672⟩,
  ⟨370, 161, 327, 26291, 27107⟩,
  ⟨371, 161, 327, 75985, 76206⟩,
  ⟨368, 161, 327, 508943, 509369⟩,
  ⟨371, 161, 327, 1075985, 1076206⟩,
  ⟨221, 161, 165, 73777, 78033⟩,
  ⟨197, 161, 165, 83666, 95826⟩,
  ⟨194, 161, 165, 95826, 107986⟩,
  ⟨212, 161, 165, 107986, 120146⟩,
  ⟨208, 161, 165, 132130, 136386⟩,
  ⟨197, 161, 165, 583666, 595826⟩,
  ⟨194, 161, 165, 595826, 607986⟩,
  ⟨212, 161, 165, 607986, 620146⟩,
  ⟨197, 161, 165, 1083666, 1095826⟩,
  ⟨194, 161, 165, 1095826, 1107986⟩
]
def windows9 : List AutoTSN.Window := [
  ⟨212, 161, 165, 1107986, 1120146⟩,
  ⟨197, 161, 165, 1583666, 1595826⟩,
  ⟨194, 161, 165, 1595826, 1607986⟩,
  ⟨212, 161, 165, 1607986, 1620146⟩,
  ⟨219, 161, 164, 32847, 41007⟩,
  ⟨222, 161, 162, 6223, 8431⟩,
  ⟨369, 161, 162, 14905, 17113⟩,
  ⟨192, 161, 162, 22226, 22898⟩,
  ⟨193, 161, 162, 27226, 27898⟩,
  ⟨182, 161, 162, 32226, 32898⟩,
  ⟨217, 161, 162, 42226, 42898⟩,
  ⟨200, 161, 162, 48762, 50970⟩,
  ⟨206, 161, 162, 53762, 55970⟩,
  ⟨185, 161, 162, 58762, 60970⟩,
  ⟨204, 161, 162, 63762, 64946⟩,
  ⟨210, 161, 162, 68762, 69946⟩,
  ⟨213, 161, 162, 73762, 74946⟩,
  ⟨218, 161, 162, 78762, 79946⟩,
  ⟨375, 161, 162, 83762, 85970⟩,
  ⟨198, 161, 162, 97010, 98194⟩,
  ⟨195, 161, 162, 102010, 103194⟩,
  ⟨189, 161, 162, 107010, 108194⟩,
  ⟨183, 161, 162, 112010, 113194⟩,
  ⟨196, 161, 162, 118034, 120242⟩,
  ⟨211, 161, 162, 123034, 125242⟩,
  ⟨220, 161, 162, 128034, 129218⟩,
  ⟨192, 161, 162, 522226, 522898⟩,
  ⟨193, 161, 162, 527226, 527898⟩,
  ⟨181, 161, 162, 596498, 597170⟩,
  ⟨216, 161, 162, 608658, 609330⟩,
  ⟨192, 161, 162, 1022226, 1022898⟩,
  ⟨193, 161, 162, 1027226, 1027898⟩,
  ⟨182, 161, 162, 1032226, 1032898⟩,
  ⟨217, 161, 162, 1042226, 1042898⟩,
  ⟨200, 161, 162, 1048762, 1050970⟩,
  ⟨206, 161, 162, 1053762, 1055970⟩,
  ⟨185, 161, 162, 1058762, 1060970⟩,
  ⟨204, 161, 162, 1063762, 1064946⟩,
  ⟨210, 161, 162, 1068762, 1069946⟩,
  ⟨213, 161, 162, 1073762, 1074946⟩,
  ⟨218, 161, 162, 1078762, 1079946⟩,
  ⟨375, 161, 162, 1083762, 1085970⟩,
  ⟨198, 161, 162, 1097010, 1098194⟩,
  ⟨195, 161, 162, 1102010, 1103194⟩,
  ⟨189, 161, 162, 1107010, 1108194⟩,
  ⟨183, 161, 162, 1112010, 1113194⟩,
  ⟨192, 161, 162, 1522226, 1522898⟩,
  ⟨193, 161, 162, 1527226, 1527898⟩,
  ⟨181, 161, 162, 1596498, 1597170⟩,
  ⟨216, 161, 162, 1608658, 1609330⟩,
  ⟨187, 161, 163, 50506, 57226⟩,
  ⟨209, 161, 163, 57226, 63946⟩,
  ⟨202, 161, 163, 108658, 115378⟩,
  ⟨187, 161, 163, 1050506, 1057226⟩,
  ⟨209, 161, 163, 1057226, 1063946⟩,
  ⟨202, 161, 163, 1108658, 1115378⟩,
  ⟨190, 161, 166, 4687, 5359⟩,
  ⟨191, 161, 166, 9687, 10359⟩,
  ⟨179, 161, 166, 14687, 15359⟩,
  ⟨180, 161, 166, 19687, 20359⟩,
  ⟨184, 161, 166, 24687, 26895⟩,
  ⟨188, 161, 166, 36687, 37359⟩,
  ⟨190, 161, 166, 504687, 505359⟩,
  ⟨191, 161, 166, 509687, 510359⟩,
  ⟨190, 161, 166, 1004687, 1005359⟩,
  ⟨191, 161, 166, 1009687, 1010359⟩,
  ⟨179, 161, 166, 1014687, 1015359⟩,
  ⟨180, 161, 166, 1019687, 1020359⟩,
  ⟨184, 161, 166, 1024687, 1026895⟩,
  ⟨188, 161, 166, 1036687, 1037359⟩,
  ⟨190, 161, 166, 1504687, 1505359⟩,
  ⟨191, 161, 166, 1509687, 1510359⟩,
  ⟨214, 161, 198, 5359, 6031⟩,
  ⟨215, 161, 198, 10359, 11031⟩,
  ⟨199, 161, 198, 16895, 19103⟩,
  ⟨205, 161, 198, 21895, 24103⟩,
  ⟨203, 161, 198, 29967, 30639⟩,
  ⟨214, 161, 198, 1005359, 1006031⟩,
  ⟨215, 161, 198, 1010359, 1011031⟩,
  ⟨199, 161, 198, 1016895, 1019103⟩,
  ⟨205, 161, 198, 1021895, 1024103⟩,
  ⟨203, 161, 198, 1029967, 1030639⟩,
  ⟨179, 166, 167, 18509, 25229⟩,
  ⟨179, 166, 167, 1018509, 1025229⟩,
  ⟨180, 166, 169, 23509, 30229⟩,
  ⟨180, 166, 169, 1023509, 1030229⟩,
  ⟨192, 166, 161, 18404, 19076⟩,
  ⟨193, 166, 161, 23404, 24076⟩,
  ⟨182, 166, 161, 28404, 29076⟩,
  ⟨187, 166, 161, 46684, 47356⟩,
  ⟨185, 166, 161, 53404, 55612⟩,
  ⟨197, 166, 161, 68356, 80516⟩,
  ⟨194, 166, 161, 80516, 92676⟩,
  ⟨198, 166, 161, 92676, 93860⟩,
  ⟨195, 166, 161, 97676, 98860⟩,
  ⟨189, 166, 161, 102676, 103860⟩,
  ⟨183, 166, 161, 107676, 108860⟩,
  ⟨196, 166, 161, 112676, 114884⟩,
  ⟨192, 166, 161, 518404, 519076⟩,
  ⟨193, 166, 161, 523404, 524076⟩,
  ⟨197, 166, 161, 568356, 580516⟩,
  ⟨194, 166, 161, 580516, 592676⟩,
  ⟨181, 166, 161, 592676, 593348⟩,
  ⟨192, 166, 161, 1018404, 1019076⟩,
  ⟨193, 166, 161, 1023404, 1024076⟩,
  ⟨182, 166, 161, 1028404, 1029076⟩,
  ⟨187, 166, 161, 1046684, 1047356⟩,
  ⟨185, 166, 161, 1053404, 1055612⟩,
  ⟨197, 166, 161, 1068356, 1080516⟩,
  ⟨194, 166, 161, 1080516, 1092676⟩,
  ⟨198, 166, 161, 1092676, 1093860⟩,
  ⟨195, 166, 161, 1097676, 1098860⟩,
  ⟨189, 166, 161, 1102676, 1103860⟩,
  ⟨183, 166, 161, 1107676, 1108860⟩,
  ⟨192, 166, 161, 1518404, 1519076⟩,
  ⟨193, 166, 161, 1523404, 1524076⟩,
  ⟨197, 166, 161, 1568356, 1580516⟩,
  ⟨194, 166, 161, 1580516, 1592676⟩,
  ⟨181, 166, 161, 1592676, 1593348⟩,
  ⟨190, 166, 170, 8509, 9181⟩,
  ⟨191, 166, 170, 13509, 14181⟩,
  ⟨184, 166, 170, 30045, 32253⟩,
  ⟨188, 166, 170, 40509, 41181⟩,
  ⟨190, 166, 170, 508509, 509181⟩,
  ⟨191, 166, 170, 513509, 514181⟩,
  ⟨190, 166, 170, 1008509, 1009181⟩,
  ⟨191, 166, 170, 1013509, 1014181⟩,
  ⟨184, 166, 170, 1030045, 1032253⟩,
  ⟨188, 166, 170, 1040509, 1041181⟩,
  ⟨190, 166, 170, 1508509, 1509181⟩,
  ⟨191, 166, 170, 1513509, 1514181⟩,
  ⟨186, 170, 172, 8281, 12537⟩,
  ⟨184, 170, 172, 35403, 37611⟩,
  ⟨188, 170, 172, 44331, 45003⟩,
  ⟨186, 170, 172, 1008281, 1012537⟩,
  ⟨184, 170, 172, 1035403, 1037611⟩,
  ⟨188, 170, 172, 1044331, 1045003⟩,
  ⟨192, 170, 166, 14582, 15254⟩,
  ⟨193, 170, 166, 19582, 20254⟩,
  ⟨187, 170, 166, 42862, 43534⟩,
  ⟨185, 170, 166, 48046, 50254⟩,
  ⟨197, 170, 166, 53046, 65206⟩,
  ⟨194, 170, 166, 65206, 77366⟩,
  ⟨198, 170, 166, 88342, 89526⟩,
  ⟨195, 170, 166, 93342, 94526⟩,
  ⟨189, 170, 166, 98342, 99526⟩,
  ⟨196, 170, 166, 107318, 109526⟩,
  ⟨192, 170, 166, 514582, 515254⟩,
  ⟨193, 170, 166, 519582, 520254⟩,
  ⟨197, 170, 166, 553046, 565206⟩,
  ⟨194, 170, 166, 565206, 577366⟩,
  ⟨192, 170, 166, 1014582, 1015254⟩,
  ⟨193, 170, 166, 1019582, 1020254⟩,
  ⟨187, 170, 166, 1042862, 1043534⟩,
  ⟨185, 170, 166, 1048046, 1050254⟩,
  ⟨197, 170, 166, 1053046, 1065206⟩,
  ⟨194, 170, 166, 1065206, 1077366⟩,
  ⟨198, 170, 166, 1088342, 1089526⟩,
  ⟨195, 170, 166, 1093342, 1094526⟩,
  ⟨189, 170, 166, 1098342, 1099526⟩,
  ⟨192, 170, 166, 1514582, 1515254⟩,
  ⟨193, 170, 166, 1519582, 1520254⟩,
  ⟨197, 170, 166, 1553046, 1565206⟩,
  ⟨194, 170, 166, 1565206, 1577366⟩,
  ⟨190, 170, 175, 12331, 13003⟩,
  ⟨191, 170, 175, 17331, 18003⟩,
  ⟨190, 170, 175, 512331, 513003⟩,
  ⟨191, 170, 175, 517331, 518003⟩,
  ⟨190, 170, 175, 1012331, 1013003⟩,
  ⟨191, 170, 175, 1017331, 1018003⟩,
  ⟨190, 170, 175, 1512331, 1513003⟩,
  ⟨191, 170, 175, 1517331, 1518003⟩,
  ⟨190, 175, 176, 16153, 22873⟩,
  ⟨190, 175, 176, 516153, 522873⟩,
  ⟨190, 175, 176, 1016153, 1022873⟩,
  ⟨190, 175, 176, 1516153, 1522873⟩,
  ⟨191, 175, 179, 21153, 27873⟩,
  ⟨191, 175, 179, 521153, 527873⟩,
  ⟨191, 175, 179, 1021153, 1027873⟩,
  ⟨191, 175, 179, 1521153, 1527873⟩,
  ⟨192, 175, 170, 10760, 11432⟩,
  ⟨193, 175, 170, 15760, 16432⟩,
  ⟨197, 175, 170, 37736, 49896⟩,
  ⟨194, 175, 170, 49896, 62056⟩,
  ⟨198, 175, 170, 84008, 85192⟩,
  ⟨195, 175, 170, 89008, 90192⟩,
  ⟨196, 175, 170, 101960, 104168⟩,
  ⟨192, 175, 170, 510760, 511432⟩,
  ⟨193, 175, 170, 515760, 516432⟩,
  ⟨197, 175, 170, 537736, 549896⟩,
  ⟨194, 175, 170, 549896, 562056⟩,
  ⟨192, 175, 170, 1010760, 1011432⟩,
  ⟨193, 175, 170, 1015760, 1016432⟩,
  ⟨197, 175, 170, 1037736, 1049896⟩,
  ⟨194, 175, 170, 1049896, 1062056⟩,
  ⟨198, 175, 170, 1084008, 1085192⟩,
  ⟨195, 175, 170, 1089008, 1090192⟩,
  ⟨192, 175, 170, 1510760, 1511432⟩,
  ⟨193, 175, 170, 1515760, 1516432⟩,
  ⟨197, 175, 170, 1537736, 1549896⟩
]
def windows10 : List AutoTSN.Window := [
  ⟨194, 175, 170, 1549896, 1562056⟩,
  ⟨197, 180, 175, 22426, 34586⟩,
  ⟨198, 180, 175, 79674, 80858⟩,
  ⟨196, 180, 175, 96602, 98810⟩,
  ⟨197, 180, 175, 522426, 534586⟩,
  ⟨197, 180, 175, 1022426, 1034586⟩,
  ⟨198, 180, 175, 1079674, 1080858⟩,
  ⟨197, 180, 175, 1522426, 1534586⟩,
  ⟨201, 184, 186, 8281, 12537⟩,
  ⟨199, 184, 186, 38327, 40535⟩,
  ⟨203, 184, 186, 45255, 45927⟩,
  ⟨201, 184, 186, 1008281, 1012537⟩,
  ⟨199, 184, 186, 1038327, 1040535⟩,
  ⟨203, 184, 186, 1045255, 1045927⟩,
  ⟨200, 184, 189, 27330, 29538⟩,
  ⟨204, 184, 189, 46426, 47610⟩,
  ⟨202, 184, 189, 93370, 94042⟩,
  ⟨200, 184, 189, 1027330, 1029538⟩,
  ⟨204, 184, 189, 1046426, 1047610⟩,
  ⟨202, 184, 189, 1093370, 1094042⟩,
  ⟨205, 189, 190, 37969, 40177⟩,
  ⟨205, 189, 190, 1037969, 1040177⟩,
  ⟨199, 189, 184, 32969, 35177⟩,
  ⟨203, 189, 184, 41433, 42105⟩,
  ⟨199, 189, 184, 1032969, 1035177⟩,
  ⟨203, 189, 184, 1041433, 1042105⟩,
  ⟨200, 189, 194, 32688, 34896⟩,
  ⟨206, 189, 194, 37688, 39896⟩,
  ⟨209, 189, 194, 45760, 46432⟩,
  ⟨204, 189, 194, 50760, 51944⟩,
  ⟨210, 189, 194, 55760, 56944⟩,
  ⟨202, 189, 194, 97192, 97864⟩,
  ⟨208, 189, 194, 109912, 114168⟩,
  ⟨200, 189, 194, 1032688, 1034896⟩,
  ⟨206, 189, 194, 1037688, 1039896⟩,
  ⟨209, 189, 194, 1045760, 1046432⟩,
  ⟨204, 189, 194, 1050760, 1051944⟩,
  ⟨210, 189, 194, 1055760, 1056944⟩,
  ⟨202, 189, 194, 1097192, 1097864⟩,
  ⟨207, 189, 191, 38872, 40056⟩,
  ⟨207, 189, 191, 1038872, 1040056⟩,
  ⟨199, 194, 189, 27611, 29819⟩,
  ⟨205, 194, 189, 32611, 34819⟩,
  ⟨203, 194, 189, 37611, 38283⟩,
  ⟨199, 194, 189, 1027611, 1029819⟩,
  ⟨205, 194, 189, 1032611, 1034819⟩,
  ⟨203, 194, 189, 1037611, 1038283⟩,
  ⟨200, 194, 198, 38046, 40254⟩,
  ⟨206, 194, 198, 43046, 45254⟩,
  ⟨209, 194, 198, 49582, 50254⟩,
  ⟨204, 194, 198, 55094, 56278⟩,
  ⟨210, 194, 198, 60094, 61278⟩,
  ⟨213, 194, 198, 65094, 66278⟩,
  ⟨212, 194, 198, 77366, 89526⟩,
  ⟨202, 194, 198, 101014, 101686⟩,
  ⟨211, 194, 198, 112318, 114526⟩,
  ⟨208, 194, 198, 117318, 121574⟩,
  ⟨212, 194, 198, 577366, 589526⟩,
  ⟨200, 194, 198, 1038046, 1040254⟩,
  ⟨206, 194, 198, 1043046, 1045254⟩,
  ⟨209, 194, 198, 1049582, 1050254⟩,
  ⟨204, 194, 198, 1055094, 1056278⟩,
  ⟨210, 194, 198, 1060094, 1061278⟩,
  ⟨213, 194, 198, 1065094, 1066278⟩,
  ⟨212, 194, 198, 1077366, 1089526⟩,
  ⟨202, 194, 198, 1101014, 1101686⟩,
  ⟨212, 194, 198, 1577366, 1589526⟩,
  ⟨214, 198, 199, 9181, 15901⟩,
  ⟨214, 198, 199, 1009181, 1015901⟩,
  ⟨215, 198, 201, 14181, 20901⟩,
  ⟨215, 198, 201, 1014181, 1020901⟩,
  ⟨217, 198, 161, 38404, 39076⟩,
  ⟨200, 198, 161, 43404, 45612⟩,
  ⟨206, 198, 161, 48404, 50612⟩,
  ⟨209, 198, 161, 53404, 54076⟩,
  ⟨204, 198, 161, 59428, 60612⟩,
  ⟨210, 198, 161, 64428, 65612⟩,
  ⟨213, 198, 161, 69428, 70612⟩,
  ⟨218, 198, 161, 74428, 75612⟩,
  ⟨212, 198, 161, 92676, 104836⟩,
  ⟨202, 198, 161, 104836, 105508⟩,
  ⟨211, 198, 161, 117676, 119884⟩,
  ⟨208, 198, 161, 124724, 128980⟩,
  ⟨212, 198, 161, 592676, 604836⟩,
  ⟨216, 198, 161, 604836, 605508⟩,
  ⟨217, 198, 161, 1038404, 1039076⟩,
  ⟨200, 198, 161, 1043404, 1045612⟩,
  ⟨206, 198, 161, 1048404, 1050612⟩,
  ⟨209, 198, 161, 1053404, 1054076⟩,
  ⟨204, 198, 161, 1059428, 1060612⟩,
  ⟨210, 198, 161, 1064428, 1065612⟩,
  ⟨213, 198, 161, 1069428, 1070612⟩,
  ⟨218, 198, 161, 1074428, 1075612⟩,
  ⟨212, 198, 161, 1092676, 1104836⟩,
  ⟨202, 198, 161, 1104836, 1105508⟩,
  ⟨212, 198, 161, 1592676, 1604836⟩,
  ⟨216, 198, 161, 1604836, 1605508⟩,
  ⟨199, 198, 194, 22253, 24461⟩,
  ⟨205, 198, 194, 27253, 29461⟩,
  ⟨203, 198, 194, 33789, 34461⟩,
  ⟨199, 198, 194, 1022253, 1024461⟩,
  ⟨205, 198, 194, 1027253, 1029461⟩,
  ⟨203, 198, 194, 1033789, 1034461⟩,
  ⟨196, 182, 180, 91369, 93577⟩,
  ⟨211, 196, 194, 107085, 109293⟩,
  ⟨208, 191, 189, 102631, 106887⟩,
  ⟨232, 213, 211, 74419, 86579⟩,
  ⟨232, 213, 211, 574419, 586579⟩,
  ⟨232, 213, 211, 1074419, 1086579⟩,
  ⟨232, 213, 211, 1574419, 1586579⟩,
  ⟨236, 217, 216, 1000, 5256⟩,
  ⟨236, 217, 216, 1001000, 1005256⟩,
  ⟨244, 223, 221, 19479, 31639⟩,
  ⟨244, 223, 221, 519479, 531639⟩,
  ⟨244, 223, 221, 1019479, 1031639⟩,
  ⟨244, 223, 221, 1519479, 1531639⟩,
  ⟨254, 232, 231, 46949, 59109⟩,
  ⟨254, 232, 231, 546949, 559109⟩,
  ⟨254, 232, 231, 1046949, 1059109⟩,
  ⟨254, 232, 231, 1546949, 1559109⟩,
  ⟨258, 236, 235, 1000, 5256⟩,
  ⟨258, 236, 235, 1001000, 1005256⟩,
  ⟨225, 208, 207, 27466, 34186⟩,
  ⟨225, 208, 207, 1027466, 1034186⟩,
  ⟨226, 210, 207, 32466, 39186⟩,
  ⟨226, 210, 207, 1032466, 1039186⟩,
  ⟨230, 212, 211, 1000, 7720⟩,
  ⟨230, 212, 211, 501000, 507720⟩,
  ⟨230, 212, 211, 1001000, 1007720⟩,
  ⟨230, 212, 211, 1501000, 1507720⟩,
  ⟨231, 215, 211, 18644, 25364⟩,
  ⟨231, 215, 211, 518644, 525364⟩,
  ⟨231, 215, 211, 1018644, 1025364⟩,
  ⟨231, 215, 211, 1518644, 1525364⟩,
  ⟨242, 222, 221, 1000, 7720⟩,
  ⟨242, 222, 221, 501000, 507720⟩,
  ⟨242, 222, 221, 1001000, 1007720⟩,
  ⟨242, 222, 221, 1501000, 1507720⟩,
  ⟨243, 225, 221, 6000, 12720⟩,
  ⟨243, 225, 221, 506000, 512720⟩,
  ⟨243, 225, 221, 1006000, 1012720⟩,
  ⟨243, 225, 221, 1506000, 1512720⟩,
  ⟨247, 228, 226, 1000, 7720⟩,
  ⟨247, 228, 226, 251000, 257720⟩,
  ⟨247, 228, 226, 501000, 507720⟩,
  ⟨247, 228, 226, 751000, 757720⟩,
  ⟨247, 228, 226, 1001000, 1007720⟩,
  ⟨247, 228, 226, 1251000, 1257720⟩,
  ⟨247, 228, 226, 1501000, 1507720⟩,
  ⟨247, 228, 226, 1751000, 1757720⟩,
  ⟨264, 241, 240, 37466, 44186⟩,
  ⟨264, 241, 240, 1037466, 1044186⟩,
  ⟨265, 243, 240, 42466, 49186⟩,
  ⟨265, 243, 240, 1042466, 1049186⟩,
  ⟨270, 206, 202, 96865, 99073⟩,
  ⟨374, 206, 202, 99073, 107233⟩,
  ⟨268, 205, 202, 1000, 2184⟩,
  ⟨227, 209, 207, 77874, 89714⟩,
  ⟨227, 209, 207, 1077874, 1089714⟩,
  ⟨233, 214, 211, 107860, 119700⟩,
  ⟨233, 214, 211, 1107860, 1119700⟩,
  ⟨239, 219, 216, 98526, 110366⟩,
  ⟨239, 219, 216, 1098526, 1110366⟩,
  ⟨245, 224, 221, 89192, 101032⟩,
  ⟨245, 224, 221, 1089192, 1101032⟩,
  ⟨248, 229, 226, 1000, 12840⟩,
  ⟨248, 229, 226, 1001000, 1012840⟩,
  ⟨255, 234, 231, 81366, 93206⟩,
  ⟨255, 234, 231, 1081366, 1093206⟩,
  ⟨261, 238, 235, 52500, 64340⟩,
  ⟨261, 238, 235, 1052500, 1064340⟩,
  ⟨266, 242, 240, 61834, 73674⟩,
  ⟨266, 242, 240, 1061834, 1073674⟩,
  ⟨237, 220, 216, 29822, 36542⟩,
  ⟨237, 220, 216, 1029822, 1036542⟩,
  ⟨259, 239, 235, 598052, 604772⟩,
  ⟨259, 239, 235, 1598052, 1604772⟩,
  ⟨252, 227, 226, 44383, 46591⟩,
  ⟨246, 227, 226, 46591, 47263⟩,
  ⟨246, 227, 226, 296591, 297263⟩,
  ⟨246, 227, 226, 546591, 547263⟩,
  ⟨246, 227, 226, 796591, 797263⟩,
  ⟨252, 227, 226, 1044383, 1046591⟩,
  ⟨246, 227, 226, 1046591, 1047263⟩,
  ⟨246, 227, 226, 1296591, 1297263⟩,
  ⟨246, 227, 226, 1546591, 1547263⟩,
  ⟨246, 227, 226, 1796591, 1797263⟩,
  ⟨240, 203, 202, 1000, 1672⟩,
  ⟨262, 203, 202, 1672, 2344⟩,
  ⟨241, 203, 202, 6000, 6672⟩,
  ⟨263, 203, 202, 6672, 7344⟩,
  ⟨228, 203, 202, 11000, 11672⟩,
  ⟨256, 203, 202, 11672, 13880⟩,
  ⟨229, 203, 202, 16000, 16672⟩,
  ⟨269, 203, 202, 16672, 20928⟩,
  ⟨251, 203, 202, 23208, 25416⟩,
  ⟨224, 203, 202, 25416, 26088⟩,
  ⟨234, 203, 202, 29464, 31672⟩,
  ⟨372, 203, 202, 34944, 39200⟩,
  ⟨267, 203, 202, 39200, 47360⟩
]
def windows11 : List AutoTSN.Window := [
  ⟨375, 203, 202, 68476, 70684⟩,
  ⟨223, 203, 202, 70684, 71356⟩,
  ⟨240, 203, 202, 501000, 501672⟩,
  ⟨241, 203, 202, 506000, 506672⟩,
  ⟨228, 203, 202, 511000, 511672⟩,
  ⟨229, 203, 202, 516000, 516672⟩,
  ⟨240, 203, 202, 1001000, 1001672⟩,
  ⟨262, 203, 202, 1001672, 1002344⟩,
  ⟨241, 203, 202, 1006000, 1006672⟩,
  ⟨263, 203, 202, 1006672, 1007344⟩,
  ⟨228, 203, 202, 1011000, 1011672⟩,
  ⟨256, 203, 202, 1011672, 1013880⟩,
  ⟨229, 203, 202, 1016000, 1016672⟩,
  ⟨251, 203, 202, 1023208, 1025416⟩,
  ⟨224, 203, 202, 1025416, 1026088⟩,
  ⟨234, 203, 202, 1029464, 1031672⟩,
  ⟨375, 203, 202, 1068476, 1070684⟩,
  ⟨223, 203, 202, 1070684, 1071356⟩,
  ⟨240, 203, 202, 1501000, 1501672⟩,
  ⟨241, 203, 202, 1506000, 1506672⟩,
  ⟨228, 203, 202, 1511000, 1511672⟩,
  ⟨229, 203, 202, 1516000, 1516672⟩,
  ⟨235, 218, 216, 39741, 41949⟩,
  ⟨235, 218, 216, 1039741, 1041949⟩,
  ⟨257, 237, 235, 50099, 52307⟩,
  ⟨257, 237, 235, 1050099, 1052307⟩,
  ⟨249, 230, 226, 583688, 590408⟩,
  ⟨249, 230, 226, 1583688, 1590408⟩,
  ⟨250, 204, 202, 13696, 20416⟩,
  ⟨260, 204, 202, 27840, 34560⟩,
  ⟨238, 204, 202, 34560, 41280⟩,
  ⟨250, 204, 202, 1013696, 1020416⟩,
  ⟨260, 204, 202, 1027840, 1034560⟩,
  ⟨238, 204, 202, 1034560, 1041280⟩,
  ⟨372, 202, 328, 42215, 42641⟩,
  ⟨375, 202, 328, 73699, 73920⟩,
  ⟨374, 202, 328, 110248, 111064⟩,
  ⟨375, 202, 328, 1073699, 1073920⟩,
  ⟨269, 202, 206, 23943, 28199⟩,
  ⟨244, 202, 206, 95904, 108064⟩,
  ⟨254, 202, 206, 108064, 120224⟩,
  ⟨232, 202, 206, 120224, 132384⟩,
  ⟨244, 202, 206, 595904, 608064⟩,
  ⟨254, 202, 206, 608064, 620224⟩,
  ⟨232, 202, 206, 620224, 632384⟩,
  ⟨244, 202, 206, 1095904, 1108064⟩,
  ⟨254, 202, 206, 1108064, 1120224⟩,
  ⟨232, 202, 206, 1120224, 1132384⟩,
  ⟨244, 202, 206, 1595904, 1608064⟩,
  ⟨254, 202, 206, 1608064, 1620224⟩,
  ⟨232, 202, 206, 1620224, 1632384⟩,
  ⟨267, 202, 205, 50375, 58535⟩,
  ⟨268, 202, 203, 5234, 6418⟩,
  ⟨230, 202, 203, 18404, 19076⟩,
  ⟨242, 202, 203, 26048, 26720⟩,
  ⟨243, 202, 203, 31048, 31720⟩,
  ⟨231, 202, 203, 36048, 36720⟩,
  ⟨225, 202, 203, 41048, 41720⟩,
  ⟨226, 202, 203, 46048, 46720⟩,
  ⟨264, 202, 203, 51048, 51720⟩,
  ⟨265, 202, 203, 56048, 56720⟩,
  ⟨235, 202, 203, 61048, 63256⟩,
  ⟨257, 202, 203, 66048, 68256⟩,
  ⟨252, 202, 203, 71048, 73256⟩,
  ⟨261, 202, 203, 76048, 77232⟩,
  ⟨266, 202, 203, 81048, 82232⟩,
  ⟨371, 202, 203, 86048, 88256⟩,
  ⟨373, 202, 203, 91862, 94070⟩,
  ⟨227, 202, 203, 97088, 98272⟩,
  ⟨270, 202, 203, 102088, 104296⟩,
  ⟨255, 202, 203, 109248, 110432⟩,
  ⟨245, 202, 203, 121408, 122592⟩,
  ⟨239, 202, 203, 126408, 127592⟩,
  ⟨233, 202, 203, 131408, 132592⟩,
  ⟨253, 202, 203, 136408, 138616⟩,
  ⟨230, 202, 203, 518404, 519076⟩,
  ⟨242, 202, 203, 526048, 526720⟩,
  ⟨243, 202, 203, 531048, 531720⟩,
  ⟨231, 202, 203, 536048, 536720⟩,
  ⟨230, 202, 203, 1018404, 1019076⟩,
  ⟨242, 202, 203, 1026048, 1026720⟩,
  ⟨243, 202, 203, 1031048, 1031720⟩,
  ⟨231, 202, 203, 1036048, 1036720⟩,
  ⟨225, 202, 203, 1041048, 1041720⟩,
  ⟨226, 202, 203, 1046048, 1046720⟩,
  ⟨264, 202, 203, 1051048, 1051720⟩,
  ⟨265, 202, 203, 1056048, 1056720⟩,
  ⟨235, 202, 203, 1061048, 1063256⟩,
  ⟨257, 202, 203, 1066048, 1068256⟩,
  ⟨252, 202, 203, 1071048, 1073256⟩,
  ⟨261, 202, 203, 1076048, 1077232⟩,
  ⟨266, 202, 203, 1081048, 1082232⟩,
  ⟨371, 202, 203, 1086048, 1088256⟩,
  ⟨227, 202, 203, 1097088, 1098272⟩,
  ⟨255, 202, 203, 1109248, 1110432⟩,
  ⟨245, 202, 203, 1121408, 1122592⟩,
  ⟨239, 202, 203, 1126408, 1127592⟩,
  ⟨233, 202, 203, 1131408, 1132592⟩,
  ⟨230, 202, 203, 1518404, 1519076⟩,
  ⟨242, 202, 203, 1526048, 1526720⟩,
  ⟨243, 202, 203, 1531048, 1531720⟩,
  ⟨231, 202, 203, 1536048, 1536720⟩,
  ⟨237, 202, 204, 51048, 57768⟩,
  ⟨249, 202, 204, 608736, 615456⟩,
  ⟨259, 202, 204, 615456, 622176⟩,
  ⟨237, 202, 204, 1051048, 1057768⟩,
  ⟨249, 202, 204, 1608736, 1615456⟩,
  ⟨259, 202, 204, 1615456, 1622176⟩,
  ⟨240, 202, 207, 4687, 5359⟩,
  ⟨241, 202, 207, 9687, 10359⟩,
  ⟨228, 202, 207, 14687, 15359⟩,
  ⟨229, 202, 207, 19687, 20359⟩,
  ⟨224, 202, 207, 29103, 29775⟩,
  ⟨234, 202, 207, 34687, 36895⟩,
  ⟨238, 202, 207, 44295, 44967⟩,
  ⟨223, 202, 207, 74371, 75043⟩,
  ⟨240, 202, 207, 504687, 505359⟩,
  ⟨241, 202, 207, 509687, 510359⟩,
  ⟨228, 202, 207, 514687, 515359⟩,
  ⟨229, 202, 207, 519687, 520359⟩,
  ⟨240, 202, 207, 1004687, 1005359⟩,
  ⟨241, 202, 207, 1009687, 1010359⟩,
  ⟨228, 202, 207, 1014687, 1015359⟩,
  ⟨229, 202, 207, 1019687, 1020359⟩,
  ⟨224, 202, 207, 1029103, 1029775⟩,
  ⟨234, 202, 207, 1034687, 1036895⟩,
  ⟨238, 202, 207, 1044295, 1044967⟩,
  ⟨223, 202, 207, 1074371, 1075043⟩,
  ⟨240, 202, 207, 1504687, 1505359⟩,
  ⟨241, 202, 207, 1509687, 1510359⟩,
  ⟨228, 202, 207, 1514687, 1515359⟩,
  ⟨229, 202, 207, 1519687, 1520359⟩,
  ⟨262, 202, 240, 5359, 6031⟩,
  ⟨263, 202, 240, 10359, 11031⟩,
  ⟨256, 202, 240, 16895, 19103⟩,
  ⟨250, 202, 240, 23431, 24103⟩,
  ⟨251, 202, 240, 28431, 30639⟩,
  ⟨260, 202, 240, 37575, 38247⟩,
  ⟨262, 202, 240, 1005359, 1006031⟩,
  ⟨263, 202, 240, 1010359, 1011031⟩,
  ⟨256, 202, 240, 1016895, 1019103⟩,
  ⟨250, 202, 240, 1023431, 1024103⟩,
  ⟨251, 202, 240, 1028431, 1030639⟩,
  ⟨260, 202, 240, 1037575, 1038247⟩,
  ⟨223, 207, 208, 78193, 84913⟩,
  ⟨223, 207, 208, 1078193, 1084913⟩,
  ⟨224, 207, 210, 32925, 39645⟩,
  ⟨224, 207, 210, 1032925, 1039645⟩,
  ⟨230, 207, 202, 14582, 15254⟩,
  ⟨242, 207, 202, 22226, 22898⟩,
  ⟨243, 207, 202, 27226, 27898⟩,
  ⟨231, 207, 202, 32226, 32898⟩,
  ⟨225, 207, 202, 37226, 37898⟩,
  ⟨226, 207, 202, 42226, 42898⟩,
  ⟨237, 207, 202, 47226, 47898⟩,
  ⟨235, 207, 202, 55690, 57898⟩,
  ⟨244, 207, 202, 80594, 92754⟩,
  ⟨227, 207, 202, 92754, 93938⟩,
  ⟨232, 207, 202, 104914, 117074⟩,
  ⟨245, 207, 202, 117074, 118258⟩,
  ⟨239, 207, 202, 122074, 123258⟩,
  ⟨233, 207, 202, 127074, 128258⟩,
  ⟨230, 207, 202, 514582, 515254⟩,
  ⟨242, 207, 202, 522226, 522898⟩,
  ⟨243, 207, 202, 527226, 527898⟩,
  ⟨231, 207, 202, 532226, 532898⟩,
  ⟨244, 207, 202, 580594, 592754⟩,
  ⟨232, 207, 202, 604914, 617074⟩,
  ⟨230, 207, 202, 1014582, 1015254⟩,
  ⟨242, 207, 202, 1022226, 1022898⟩,
  ⟨243, 207, 202, 1027226, 1027898⟩,
  ⟨231, 207, 202, 1032226, 1032898⟩,
  ⟨225, 207, 202, 1037226, 1037898⟩,
  ⟨226, 207, 202, 1042226, 1042898⟩,
  ⟨237, 207, 202, 1047226, 1047898⟩,
  ⟨235, 207, 202, 1055690, 1057898⟩,
  ⟨244, 207, 202, 1080594, 1092754⟩,
  ⟨227, 207, 202, 1092754, 1093938⟩,
  ⟨232, 207, 202, 1104914, 1117074⟩,
  ⟨245, 207, 202, 1117074, 1118258⟩,
  ⟨239, 207, 202, 1122074, 1123258⟩,
  ⟨233, 207, 202, 1127074, 1128258⟩,
  ⟨230, 207, 202, 1514582, 1515254⟩,
  ⟨242, 207, 202, 1522226, 1522898⟩,
  ⟨243, 207, 202, 1527226, 1527898⟩,
  ⟨231, 207, 202, 1532226, 1532898⟩,
  ⟨244, 207, 202, 1580594, 1592754⟩,
  ⟨232, 207, 202, 1604914, 1617074⟩,
  ⟨240, 207, 211, 8509, 9181⟩,
  ⟨241, 207, 211, 13509, 14181⟩,
  ⟨228, 207, 211, 18509, 19181⟩,
  ⟨229, 207, 211, 23509, 24181⟩,
  ⟨234, 207, 211, 40045, 42253⟩,
  ⟨238, 207, 211, 48117, 48789⟩,
  ⟨240, 207, 211, 508509, 509181⟩,
  ⟨241, 207, 211, 513509, 514181⟩,
  ⟨228, 207, 211, 518509, 519181⟩,
  ⟨229, 207, 211, 523509, 524181⟩,
  ⟨240, 207, 211, 1008509, 1009181⟩,
  ⟨241, 207, 211, 1013509, 1014181⟩
]
def windows12 : List AutoTSN.Window := [
  ⟨228, 207, 211, 1018509, 1019181⟩,
  ⟨229, 207, 211, 1023509, 1024181⟩,
  ⟨234, 207, 211, 1040045, 1042253⟩,
  ⟨238, 207, 211, 1048117, 1048789⟩,
  ⟨240, 207, 211, 1508509, 1509181⟩,
  ⟨241, 207, 211, 1513509, 1514181⟩,
  ⟨228, 207, 211, 1518509, 1519181⟩,
  ⟨229, 207, 211, 1523509, 1524181⟩,
  ⟨228, 211, 212, 22331, 29051⟩,
  ⟨228, 211, 212, 522331, 529051⟩,
  ⟨228, 211, 212, 1022331, 1029051⟩,
  ⟨228, 211, 212, 1522331, 1529051⟩,
  ⟨229, 211, 215, 27331, 34051⟩,
  ⟨229, 211, 215, 527331, 534051⟩,
  ⟨229, 211, 215, 1027331, 1034051⟩,
  ⟨229, 211, 215, 1527331, 1534051⟩,
  ⟨230, 211, 207, 10760, 11432⟩,
  ⟨242, 211, 207, 18404, 19076⟩,
  ⟨243, 211, 207, 23404, 24076⟩,
  ⟨231, 211, 207, 28404, 29076⟩,
  ⟨237, 211, 207, 43404, 44076⟩,
  ⟨235, 211, 207, 50332, 52540⟩,
  ⟨244, 211, 207, 65284, 77444⟩,
  ⟨232, 211, 207, 89604, 101764⟩,
  ⟨245, 211, 207, 112740, 113924⟩,
  ⟨239, 211, 207, 117740, 118924⟩,
  ⟨233, 211, 207, 122740, 123924⟩,
  ⟨230, 211, 207, 510760, 511432⟩,
  ⟨242, 211, 207, 518404, 519076⟩,
  ⟨243, 211, 207, 523404, 524076⟩,
  ⟨231, 211, 207, 528404, 529076⟩,
  ⟨244, 211, 207, 565284, 577444⟩,
  ⟨232, 211, 207, 589604, 601764⟩,
  ⟨230, 211, 207, 1010760, 1011432⟩,
  ⟨242, 211, 207, 1018404, 1019076⟩,
  ⟨243, 211, 207, 1023404, 1024076⟩,
  ⟨231, 211, 207, 1028404, 1029076⟩,
  ⟨237, 211, 207, 1043404, 1044076⟩,
  ⟨235, 211, 207, 1050332, 1052540⟩,
  ⟨244, 211, 207, 1065284, 1077444⟩,
  ⟨232, 211, 207, 1089604, 1101764⟩,
  ⟨245, 211, 207, 1112740, 1113924⟩,
  ⟨239, 211, 207, 1117740, 1118924⟩,
  ⟨233, 211, 207, 1122740, 1123924⟩,
  ⟨230, 211, 207, 1510760, 1511432⟩,
  ⟨242, 211, 207, 1518404, 1519076⟩,
  ⟨243, 211, 207, 1523404, 1524076⟩,
  ⟨231, 211, 207, 1528404, 1529076⟩,
  ⟨244, 211, 207, 1565284, 1577444⟩,
  ⟨232, 211, 207, 1589604, 1601764⟩,
  ⟨240, 211, 216, 12331, 13003⟩,
  ⟨241, 211, 216, 17331, 18003⟩,
  ⟨234, 211, 216, 45403, 47611⟩,
  ⟨238, 211, 216, 51939, 52611⟩,
  ⟨240, 211, 216, 512331, 513003⟩,
  ⟨241, 211, 216, 517331, 518003⟩,
  ⟨240, 211, 216, 1012331, 1013003⟩,
  ⟨241, 211, 216, 1017331, 1018003⟩,
  ⟨234, 211, 216, 1045403, 1047611⟩,
  ⟨238, 211, 216, 1051939, 1052611⟩,
  ⟨240, 211, 216, 1512331, 1513003⟩,
  ⟨241, 211, 216, 1517331, 1518003⟩,
  ⟨236, 216, 218, 8281, 12537⟩,
  ⟨234, 216, 218, 50761, 52969⟩,
  ⟨238, 216, 218, 55761, 56433⟩,
  ⟨236, 216, 218, 1008281, 1012537⟩,
  ⟨234, 216, 218, 1050761, 1052969⟩,
  ⟨238, 216, 218, 1055761, 1056433⟩,
  ⟨242, 216, 211, 14582, 15254⟩,
  ⟨243, 216, 211, 19582, 20254⟩,
  ⟨237, 216, 211, 39582, 40254⟩,
  ⟨235, 216, 211, 44974, 47182⟩,
  ⟨244, 216, 211, 49974, 62134⟩,
  ⟨245, 216, 211, 108406, 109590⟩,
  ⟨239, 216, 211, 113406, 114590⟩,
  ⟨242, 216, 211, 514582, 515254⟩,
  ⟨243, 216, 211, 519582, 520254⟩,
  ⟨244, 216, 211, 549974, 562134⟩,
  ⟨242, 216, 211, 1014582, 1015254⟩,
  ⟨243, 216, 211, 1019582, 1020254⟩,
  ⟨237, 216, 211, 1039582, 1040254⟩,
  ⟨235, 216, 211, 1044974, 1047182⟩,
  ⟨244, 216, 211, 1049974, 1062134⟩,
  ⟨245, 216, 211, 1108406, 1109590⟩,
  ⟨239, 216, 211, 1113406, 1114590⟩,
  ⟨242, 216, 211, 1514582, 1515254⟩,
  ⟨243, 216, 211, 1519582, 1520254⟩,
  ⟨244, 216, 211, 1549974, 1562134⟩,
  ⟨240, 216, 221, 16153, 16825⟩,
  ⟨241, 216, 221, 21153, 21825⟩,
  ⟨240, 216, 221, 516153, 516825⟩,
  ⟨241, 216, 221, 521153, 521825⟩,
  ⟨240, 216, 221, 1016153, 1016825⟩,
  ⟨241, 216, 221, 1021153, 1021825⟩,
  ⟨240, 216, 221, 1516153, 1516825⟩,
  ⟨241, 216, 221, 1521153, 1521825⟩,
  ⟨240, 221, 222, 19975, 26695⟩,
  ⟨240, 221, 222, 519975, 526695⟩,
  ⟨240, 221, 222, 1019975, 1026695⟩,
  ⟨240, 221, 222, 1519975, 1526695⟩,
  ⟨241, 221, 225, 24975, 31695⟩,
  ⟨241, 221, 225, 524975, 531695⟩,
  ⟨241, 221, 225, 1024975, 1031695⟩,
  ⟨241, 221, 225, 1524975, 1531695⟩,
  ⟨242, 221, 216, 10760, 11432⟩,
  ⟨243, 221, 216, 15760, 16432⟩,
  ⟨244, 221, 216, 34664, 46824⟩,
  ⟨245, 221, 216, 104072, 105256⟩,
  ⟨242, 221, 216, 510760, 511432⟩,
  ⟨243, 221, 216, 515760, 516432⟩,
  ⟨244, 221, 216, 534664, 546824⟩,
  ⟨242, 221, 216, 1010760, 1011432⟩,
  ⟨243, 221, 216, 1015760, 1016432⟩,
  ⟨244, 221, 216, 1034664, 1046824⟩,
  ⟨245, 221, 216, 1104072, 1105256⟩,
  ⟨242, 221, 216, 1510760, 1511432⟩,
  ⟨243, 221, 216, 1515760, 1516432⟩,
  ⟨244, 221, 216, 1534664, 1546824⟩,
  ⟨250, 226, 228, 38719, 45439⟩,
  ⟨246, 226, 228, 50288, 57008⟩,
  ⟨246, 226, 228, 300288, 307008⟩,
  ⟨246, 226, 228, 550288, 557008⟩,
  ⟨246, 226, 228, 800288, 807008⟩,
  ⟨250, 226, 228, 1038719, 1045439⟩,
  ⟨246, 226, 228, 1050288, 1057008⟩,
  ⟨246, 226, 228, 1300288, 1307008⟩,
  ⟨246, 226, 228, 1550288, 1557008⟩,
  ⟨246, 226, 228, 1800288, 1807008⟩,
  ⟨247, 226, 227, 10760, 11432⟩,
  ⟨248, 226, 227, 15880, 17064⟩,
  ⟨251, 226, 227, 49863, 52071⟩,
  ⟨247, 226, 227, 260760, 261432⟩,
  ⟨247, 226, 227, 510760, 511432⟩,
  ⟨247, 226, 227, 760760, 761432⟩,
  ⟨247, 226, 227, 1010760, 1011432⟩,
  ⟨248, 226, 227, 1015880, 1017064⟩,
  ⟨251, 226, 227, 1049863, 1052071⟩,
  ⟨247, 226, 227, 1260760, 1261432⟩,
  ⟨247, 226, 227, 1510760, 1511432⟩,
  ⟨247, 226, 227, 1760760, 1761432⟩,
  ⟨252, 226, 231, 49616, 51824⟩,
  ⟨249, 226, 231, 593448, 594120⟩,
  ⟨252, 226, 231, 1049616, 1051824⟩,
  ⟨249, 226, 231, 1593448, 1594120⟩,
  ⟨250, 231, 226, 34897, 35569⟩,
  ⟨251, 231, 226, 44505, 46713⟩,
  ⟨250, 231, 226, 1034897, 1035569⟩,
  ⟨251, 231, 226, 1044505, 1046713⟩,
  ⟨252, 231, 235, 54974, 57182⟩,
  ⟨254, 231, 235, 62134, 74294⟩,
  ⟨255, 231, 235, 96246, 97430⟩,
  ⟨253, 231, 235, 120334, 122542⟩,
  ⟨254, 231, 235, 562134, 574294⟩,
  ⟨249, 231, 235, 597270, 597942⟩,
  ⟨252, 231, 235, 1054974, 1057182⟩,
  ⟨254, 231, 235, 1062134, 1074294⟩,
  ⟨255, 231, 235, 1096246, 1097430⟩,
  ⟨254, 231, 235, 1562134, 1574294⟩,
  ⟨249, 231, 235, 1597270, 1597942⟩,
  ⟨258, 235, 237, 8281, 12537⟩,
  ⟨256, 235, 237, 27611, 29819⟩,
  ⟨260, 235, 237, 45219, 45891⟩,
  ⟨258, 235, 237, 1008281, 1012537⟩,
  ⟨256, 235, 237, 1027611, 1029819⟩,
  ⟨260, 235, 237, 1045219, 1045891⟩,
  ⟨250, 235, 231, 31075, 31747⟩,
  ⟨251, 235, 231, 39147, 41355⟩,
  ⟨250, 235, 231, 1031075, 1031747⟩,
  ⟨251, 235, 231, 1039147, 1041355⟩,
  ⟨257, 235, 240, 55332, 57540⟩,
  ⟨252, 235, 240, 60332, 62540⟩,
  ⟨261, 235, 240, 67380, 68564⟩,
  ⟨254, 235, 240, 77444, 89604⟩,
  ⟨255, 235, 240, 100580, 101764⟩,
  ⟨253, 235, 240, 125692, 127900⟩,
  ⟨254, 235, 240, 577444, 589604⟩,
  ⟨249, 235, 240, 601092, 601764⟩,
  ⟨259, 235, 240, 607812, 608484⟩,
  ⟨257, 235, 240, 1055332, 1057540⟩,
  ⟨252, 235, 240, 1060332, 1062540⟩,
  ⟨261, 235, 240, 1067380, 1068564⟩,
  ⟨254, 235, 240, 1077444, 1089604⟩,
  ⟨255, 235, 240, 1100580, 1101764⟩,
  ⟨254, 235, 240, 1577444, 1589604⟩,
  ⟨249, 235, 240, 1601092, 1601764⟩,
  ⟨259, 235, 240, 1607812, 1608484⟩,
  ⟨262, 240, 241, 9181, 15901⟩,
  ⟨262, 240, 241, 1009181, 1015901⟩,
  ⟨263, 240, 243, 14181, 20901⟩,
  ⟨263, 240, 243, 1014181, 1020901⟩,
  ⟨264, 240, 202, 47226, 47898⟩,
  ⟨265, 240, 202, 52226, 52898⟩,
  ⟨257, 240, 202, 60690, 62898⟩,
  ⟨252, 240, 202, 65690, 67898⟩,
  ⟨261, 240, 202, 71714, 72898⟩,
  ⟨266, 240, 202, 76714, 77898⟩,
  ⟨254, 240, 202, 92754, 104914⟩,
  ⟨255, 240, 202, 104914, 106098⟩,
  ⟨253, 240, 202, 131050, 133258⟩,
  ⟨254, 240, 202, 592754, 604914⟩
]
def windows13 : List AutoTSN.Window := [
  ⟨249, 240, 202, 604914, 605586⟩,
  ⟨259, 240, 202, 611634, 612306⟩,
  ⟨264, 240, 202, 1047226, 1047898⟩,
  ⟨265, 240, 202, 1052226, 1052898⟩,
  ⟨257, 240, 202, 1060690, 1062898⟩,
  ⟨252, 240, 202, 1065690, 1067898⟩,
  ⟨261, 240, 202, 1071714, 1072898⟩,
  ⟨266, 240, 202, 1076714, 1077898⟩,
  ⟨254, 240, 202, 1092754, 1104914⟩,
  ⟨255, 240, 202, 1104914, 1106098⟩,
  ⟨254, 240, 202, 1592754, 1604914⟩,
  ⟨249, 240, 202, 1604914, 1605586⟩,
  ⟨259, 240, 202, 1611634, 1612306⟩,
  ⟨256, 240, 235, 22253, 24461⟩,
  ⟨250, 240, 235, 27253, 27925⟩,
  ⟨251, 240, 235, 33789, 35997⟩,
  ⟨260, 240, 235, 41397, 42069⟩,
  ⟨256, 240, 235, 1022253, 1024461⟩,
  ⟨250, 240, 235, 1027253, 1027925⟩,
  ⟨251, 240, 235, 1033789, 1035997⟩,
  ⟨260, 240, 235, 1041397, 1042069⟩,
  ⟨253, 233, 231, 115101, 117309⟩,
  ⟨271, 250, 249, 114753, 116961⟩,
  ⟨273, 252, 249, 53529, 55737⟩,
  ⟨273, 252, 249, 1053529, 1055737⟩,
  ⟨277, 254, 253, 1000, 5256⟩,
  ⟨277, 254, 253, 1001000, 1005256⟩,
  ⟨282, 260, 258, 89037, 91245⟩,
  ⟨282, 260, 258, 1089037, 1091245⟩,
  ⟨288, 264, 262, 5575, 17735⟩,
  ⟨288, 264, 262, 505575, 517735⟩,
  ⟨288, 264, 262, 1005575, 1017735⟩,
  ⟨288, 264, 262, 1505575, 1517735⟩,
  ⟨291, 268, 267, 17735, 29895⟩,
  ⟨291, 268, 267, 517735, 529895⟩,
  ⟨291, 268, 267, 1017735, 1029895⟩,
  ⟨291, 268, 267, 1517735, 1529895⟩,
  ⟨294, 272, 271, 7909, 20069⟩,
  ⟨294, 272, 271, 507909, 520069⟩,
  ⟨294, 272, 271, 1007909, 1020069⟩,
  ⟨294, 272, 271, 1507909, 1520069⟩,
  ⟨298, 276, 275, 1000, 5256⟩,
  ⟨298, 276, 275, 1001000, 1005256⟩,
  ⟨286, 263, 262, 1000, 7720⟩,
  ⟨286, 263, 262, 501000, 507720⟩,
  ⟨286, 263, 262, 1001000, 1007720⟩,
  ⟨286, 263, 262, 1501000, 1507720⟩,
  ⟨287, 266, 262, 6000, 12720⟩,
  ⟨287, 266, 262, 506000, 512720⟩,
  ⟨287, 266, 262, 1006000, 1012720⟩,
  ⟨287, 266, 262, 1506000, 1512720⟩,
  ⟨304, 281, 280, 556114, 562834⟩,
  ⟨304, 281, 280, 1556114, 1562834⟩,
  ⟨305, 283, 280, 581250, 587970⟩,
  ⟨305, 283, 280, 1581250, 1587970⟩,
  ⟨310, 248, 244, 125121, 127329⟩,
  ⟨378, 248, 244, 127329, 135489⟩,
  ⟨308, 247, 244, 1000, 2184⟩,
  ⟨274, 251, 249, 34906, 46746⟩,
  ⟨274, 251, 249, 1034906, 1046746⟩,
  ⟨280, 256, 253, 25572, 37412⟩,
  ⟨280, 256, 253, 1025572, 1037412⟩,
  ⟨283, 261, 258, 555302, 567142⟩,
  ⟨283, 261, 258, 1555302, 1567142⟩,
  ⟨289, 265, 262, 50968, 62808⟩,
  ⟨289, 265, 262, 1050968, 1062808⟩,
  ⟨292, 270, 267, 63128, 74968⟩,
  ⟨292, 270, 267, 1063128, 1074968⟩,
  ⟨295, 274, 271, 72462, 84302⟩,
  ⟨295, 274, 271, 1072462, 1084302⟩,
  ⟨301, 278, 275, 81796, 93636⟩,
  ⟨301, 278, 275, 1081796, 1093636⟩,
  ⟨306, 282, 280, 50994, 62834⟩,
  ⟨306, 282, 280, 1050994, 1062834⟩,
  ⟨278, 257, 253, 1000, 7720⟩,
  ⟨278, 257, 253, 1001000, 1007720⟩,
  ⟨299, 279, 275, 7720, 14440⟩,
  ⟨299, 279, 275, 1007720, 1014440⟩,
  ⟨284, 245, 244, 1000, 1672⟩,
  ⟨302, 245, 244, 1672, 2344⟩,
  ⟨285, 245, 244, 6000, 6672⟩,
  ⟨303, 245, 244, 6672, 7344⟩,
  ⟨275, 245, 244, 9464, 11672⟩,
  ⟨296, 245, 244, 11672, 13880⟩,
  ⟨309, 245, 244, 13880, 18136⟩,
  ⟨281, 245, 244, 20488, 24744⟩,
  ⟨272, 245, 244, 27536, 29744⟩,
  ⟨376, 245, 244, 29744, 34000⟩,
  ⟨307, 245, 244, 34000, 42160⟩,
  ⟨284, 245, 244, 501000, 501672⟩,
  ⟨379, 245, 244, 501672, 503880⟩,
  ⟨285, 245, 244, 506000, 506672⟩,
  ⟨284, 245, 244, 1001000, 1001672⟩,
  ⟨302, 245, 244, 1001672, 1002344⟩,
  ⟨285, 245, 244, 1006000, 1006672⟩,
  ⟨303, 245, 244, 1006672, 1007344⟩,
  ⟨275, 245, 244, 1009464, 1011672⟩,
  ⟨296, 245, 244, 1011672, 1013880⟩,
  ⟨284, 245, 244, 1501000, 1501672⟩,
  ⟨379, 245, 244, 1501672, 1503880⟩,
  ⟨285, 245, 244, 1506000, 1506672⟩,
  ⟨276, 255, 253, 23171, 25379⟩,
  ⟨276, 255, 253, 1023171, 1025379⟩,
  ⟨297, 277, 275, 28171, 30379⟩,
  ⟨297, 277, 275, 1028171, 1030379⟩,
  ⟨279, 246, 244, 13024, 19744⟩,
  ⟨300, 246, 244, 19744, 26464⟩,
  ⟨279, 246, 244, 1013024, 1019744⟩,
  ⟨300, 246, 244, 1019744, 1026464⟩,
  ⟨376, 244, 329, 37015, 37441⟩,
  ⟨378, 244, 329, 138504, 139320⟩,
  ⟨379, 244, 329, 506895, 507116⟩,
  ⟨379, 244, 329, 1506895, 1507116⟩,
  ⟨309, 244, 248, 21151, 25407⟩,
  ⟨294, 244, 248, 69024, 81184⟩,
  ⟨288, 244, 248, 82000, 94160⟩,
  ⟨291, 244, 248, 94160, 106320⟩,
  ⟨294, 244, 248, 569024, 581184⟩,
  ⟨288, 244, 248, 582000, 594160⟩,
  ⟨291, 244, 248, 594160, 606320⟩,
  ⟨294, 244, 248, 1069024, 1081184⟩,
  ⟨288, 244, 248, 1082000, 1094160⟩,
  ⟨291, 244, 248, 1094160, 1106320⟩,
  ⟨294, 244, 248, 1569024, 1581184⟩,
  ⟨288, 244, 248, 1582000, 1594160⟩,
  ⟨291, 244, 248, 1594160, 1606320⟩,
  ⟨307, 244, 247, 45175, 53335⟩,
  ⟨308, 244, 245, 5234, 6418⟩,
  ⟨383, 244, 245, 17630, 19838⟩,
  ⟨286, 244, 245, 26048, 26720⟩,
  ⟨287, 244, 245, 31048, 31720⟩,
  ⟨276, 244, 245, 39120, 41328⟩,
  ⟨297, 244, 245, 44120, 46328⟩,
  ⟨280, 244, 245, 49120, 50304⟩,
  ⟨274, 244, 245, 54120, 55304⟩,
  ⟨273, 244, 245, 64120, 66328⟩,
  ⟨306, 244, 245, 70208, 71392⟩,
  ⟨377, 244, 245, 75208, 77416⟩,
  ⟨289, 244, 245, 83184, 84368⟩,
  ⟨292, 244, 245, 95344, 96528⟩,
  ⟨295, 244, 245, 100344, 101528⟩,
  ⟨301, 244, 245, 105344, 106528⟩,
  ⟨282, 244, 245, 110344, 112552⟩,
  ⟨290, 244, 245, 115344, 117552⟩,
  ⟨293, 244, 245, 120344, 122552⟩,
  ⟨271, 244, 245, 125344, 127552⟩,
  ⟨310, 244, 245, 130344, 132552⟩,
  ⟨286, 244, 245, 526048, 526720⟩,
  ⟨287, 244, 245, 531048, 531720⟩,
  ⟨304, 244, 245, 569696, 570368⟩,
  ⟨283, 244, 245, 583184, 584368⟩,
  ⟨305, 244, 245, 594832, 595504⟩,
  ⟨383, 244, 245, 1017630, 1019838⟩,
  ⟨286, 244, 245, 1026048, 1026720⟩,
  ⟨287, 244, 245, 1031048, 1031720⟩,
  ⟨276, 244, 245, 1039120, 1041328⟩,
  ⟨297, 244, 245, 1044120, 1046328⟩,
  ⟨280, 244, 245, 1049120, 1050304⟩,
  ⟨274, 244, 245, 1054120, 1055304⟩,
  ⟨273, 244, 245, 1064120, 1066328⟩,
  ⟨306, 244, 245, 1070208, 1071392⟩,
  ⟨289, 244, 245, 1083184, 1084368⟩,
  ⟨292, 244, 245, 1095344, 1096528⟩,
  ⟨295, 244, 245, 1100344, 1101528⟩,
  ⟨301, 244, 245, 1105344, 1106528⟩,
  ⟨282, 244, 245, 1110344, 1112552⟩,
  ⟨286, 244, 245, 1526048, 1526720⟩,
  ⟨287, 244, 245, 1531048, 1531720⟩,
  ⟨304, 244, 245, 1569696, 1570368⟩,
  ⟨283, 244, 245, 1583184, 1584368⟩,
  ⟨305, 244, 245, 1594832, 1595504⟩,
  ⟨278, 244, 246, 18404, 25124⟩,
  ⟨299, 244, 246, 25124, 31844⟩,
  ⟨278, 244, 246, 1018404, 1025124⟩,
  ⟨299, 244, 246, 1025124, 1031844⟩,
  ⟨284, 244, 249, 4687, 5359⟩,
  ⟨285, 244, 249, 9687, 10359⟩,
  ⟨275, 244, 249, 14687, 16895⟩,
  ⟨279, 244, 249, 22759, 23431⟩,
  ⟨281, 244, 249, 27759, 32015⟩,
  ⟨272, 244, 249, 32759, 34967⟩,
  ⟨284, 244, 249, 504687, 505359⟩,
  ⟨285, 244, 249, 509687, 510359⟩,
  ⟨284, 244, 249, 1004687, 1005359⟩,
  ⟨285, 244, 249, 1009687, 1010359⟩,
  ⟨275, 244, 249, 1014687, 1016895⟩,
  ⟨279, 244, 249, 1022759, 1023431⟩,
  ⟨284, 244, 249, 1504687, 1505359⟩,
  ⟨285, 244, 249, 1509687, 1510359⟩,
  ⟨302, 244, 280, 5359, 6031⟩,
  ⟨303, 244, 280, 10359, 11031⟩,
  ⟨296, 244, 280, 16895, 19103⟩,
  ⟨300, 244, 280, 29479, 30151⟩,
  ⟨302, 244, 280, 1005359, 1006031⟩,
  ⟨303, 244, 280, 1010359, 1011031⟩,
  ⟨296, 244, 280, 1016895, 1019103⟩,
  ⟨300, 244, 280, 1029479, 1030151⟩,
  ⟨272, 249, 250, 38117, 40325⟩,
  ⟨278, 249, 244, 14582, 15254⟩,
  ⟨286, 249, 244, 22226, 22898⟩
]
def windows14 : List AutoTSN.Window := [
  ⟨287, 249, 244, 27226, 27898⟩,
  ⟨276, 249, 244, 33762, 35970⟩,
  ⟨280, 249, 244, 44786, 45970⟩,
  ⟨274, 249, 244, 49786, 50970⟩,
  ⟨273, 249, 244, 58762, 60970⟩,
  ⟨288, 249, 244, 66690, 78850⟩,
  ⟨289, 249, 244, 78850, 80034⟩,
  ⟨282, 249, 244, 104986, 107194⟩,
  ⟨271, 249, 244, 119986, 122194⟩,
  ⟨286, 249, 244, 522226, 522898⟩,
  ⟨287, 249, 244, 527226, 527898⟩,
  ⟨288, 249, 244, 566690, 578850⟩,
  ⟨283, 249, 244, 578850, 580034⟩,
  ⟨278, 249, 244, 1014582, 1015254⟩,
  ⟨286, 249, 244, 1022226, 1022898⟩,
  ⟨287, 249, 244, 1027226, 1027898⟩,
  ⟨276, 249, 244, 1033762, 1035970⟩,
  ⟨280, 249, 244, 1044786, 1045970⟩,
  ⟨274, 249, 244, 1049786, 1050970⟩,
  ⟨273, 249, 244, 1058762, 1060970⟩,
  ⟨288, 249, 244, 1066690, 1078850⟩,
  ⟨289, 249, 244, 1078850, 1080034⟩,
  ⟨282, 249, 244, 1104986, 1107194⟩,
  ⟨286, 249, 244, 1522226, 1522898⟩,
  ⟨287, 249, 244, 1527226, 1527898⟩,
  ⟨288, 249, 244, 1566690, 1578850⟩,
  ⟨283, 249, 244, 1578850, 1580034⟩,
  ⟨284, 249, 253, 8509, 9181⟩,
  ⟨285, 249, 253, 13509, 14181⟩,
  ⟨275, 249, 253, 20045, 22253⟩,
  ⟨279, 249, 253, 26581, 27253⟩,
  ⟨281, 249, 253, 35165, 39421⟩,
  ⟨284, 249, 253, 508509, 509181⟩,
  ⟨285, 249, 253, 513509, 514181⟩,
  ⟨284, 249, 253, 1008509, 1009181⟩,
  ⟨285, 249, 253, 1013509, 1014181⟩,
  ⟨275, 249, 253, 1020045, 1022253⟩,
  ⟨279, 249, 253, 1026581, 1027253⟩,
  ⟨284, 249, 253, 1508509, 1509181⟩,
  ⟨285, 249, 253, 1513509, 1514181⟩,
  ⟨277, 253, 255, 8281, 12537⟩,
  ⟨275, 253, 255, 25403, 27611⟩,
  ⟨279, 253, 255, 30403, 31075⟩,
  ⟨277, 253, 255, 1008281, 1012537⟩,
  ⟨275, 253, 255, 1025403, 1027611⟩,
  ⟨279, 253, 255, 1030403, 1031075⟩,
  ⟨278, 253, 249, 10760, 11432⟩,
  ⟨286, 253, 249, 18404, 19076⟩,
  ⟨287, 253, 249, 23404, 24076⟩,
  ⟨276, 253, 249, 28404, 30612⟩,
  ⟨280, 253, 249, 40452, 41636⟩,
  ⟨288, 253, 249, 51380, 63540⟩,
  ⟨289, 253, 249, 74516, 75700⟩,
  ⟨282, 253, 249, 99628, 101836⟩,
  ⟨286, 253, 249, 518404, 519076⟩,
  ⟨287, 253, 249, 523404, 524076⟩,
  ⟨288, 253, 249, 551380, 563540⟩,
  ⟨283, 253, 249, 574516, 575700⟩,
  ⟨278, 253, 249, 1010760, 1011432⟩,
  ⟨286, 253, 249, 1018404, 1019076⟩,
  ⟨287, 253, 249, 1023404, 1024076⟩,
  ⟨276, 253, 249, 1028404, 1030612⟩,
  ⟨280, 253, 249, 1040452, 1041636⟩,
  ⟨288, 253, 249, 1051380, 1063540⟩,
  ⟨289, 253, 249, 1074516, 1075700⟩,
  ⟨282, 253, 249, 1099628, 1101836⟩,
  ⟨286, 253, 249, 1518404, 1519076⟩,
  ⟨287, 253, 249, 1523404, 1524076⟩,
  ⟨288, 253, 249, 1551380, 1563540⟩,
  ⟨283, 253, 249, 1574516, 1575700⟩,
  ⟨284, 253, 258, 12331, 13003⟩,
  ⟨285, 253, 258, 17331, 18003⟩,
  ⟨281, 253, 258, 42571, 46827⟩,
  ⟨284, 253, 258, 512331, 513003⟩,
  ⟨285, 253, 258, 517331, 518003⟩,
  ⟨284, 253, 258, 1012331, 1013003⟩,
  ⟨285, 253, 258, 1017331, 1018003⟩,
  ⟨284, 253, 258, 1512331, 1513003⟩,
  ⟨285, 253, 258, 1517331, 1518003⟩,
  ⟨281, 258, 259, 49977, 54233⟩,
  ⟨286, 258, 253, 14582, 15254⟩,
  ⟨287, 258, 253, 19582, 20254⟩,
  ⟨288, 258, 253, 36070, 48230⟩,
  ⟨289, 258, 253, 70182, 71366⟩,
  ⟨282, 258, 253, 94270, 96478⟩,
  ⟨286, 258, 253, 514582, 515254⟩,
  ⟨287, 258, 253, 519582, 520254⟩,
  ⟨288, 258, 253, 536070, 548230⟩,
  ⟨283, 258, 253, 570182, 571366⟩,
  ⟨286, 258, 253, 1014582, 1015254⟩,
  ⟨287, 258, 253, 1019582, 1020254⟩,
  ⟨288, 258, 253, 1036070, 1048230⟩,
  ⟨289, 258, 253, 1070182, 1071366⟩,
  ⟨282, 258, 253, 1094270, 1096478⟩,
  ⟨286, 258, 253, 1514582, 1515254⟩,
  ⟨287, 258, 253, 1519582, 1520254⟩,
  ⟨288, 258, 253, 1536070, 1548230⟩,
  ⟨283, 258, 253, 1570182, 1571366⟩,
  ⟨284, 258, 262, 16153, 16825⟩,
  ⟨285, 258, 262, 21153, 21825⟩,
  ⟨284, 258, 262, 516153, 516825⟩,
  ⟨285, 258, 262, 521153, 521825⟩,
  ⟨284, 258, 262, 1016153, 1016825⟩,
  ⟨285, 258, 262, 1021153, 1021825⟩,
  ⟨284, 258, 262, 1516153, 1516825⟩,
  ⟨285, 258, 262, 1521153, 1521825⟩,
  ⟨284, 262, 263, 19975, 26695⟩,
  ⟨284, 262, 263, 519975, 526695⟩,
  ⟨284, 262, 263, 1019975, 1026695⟩,
  ⟨284, 262, 263, 1519975, 1526695⟩,
  ⟨285, 262, 266, 24975, 31695⟩,
  ⟨285, 262, 266, 524975, 531695⟩,
  ⟨285, 262, 266, 1024975, 1031695⟩,
  ⟨285, 262, 266, 1524975, 1531695⟩,
  ⟨286, 262, 258, 10760, 11432⟩,
  ⟨287, 262, 258, 15760, 16432⟩,
  ⟨288, 262, 258, 20760, 32920⟩,
  ⟨289, 262, 258, 65848, 67032⟩,
  ⟨286, 262, 258, 510760, 511432⟩,
  ⟨287, 262, 258, 515760, 516432⟩,
  ⟨288, 262, 258, 520760, 532920⟩,
  ⟨286, 262, 258, 1010760, 1011432⟩,
  ⟨287, 262, 258, 1015760, 1016432⟩,
  ⟨288, 262, 258, 1020760, 1032920⟩,
  ⟨289, 262, 258, 1065848, 1067032⟩,
  ⟨286, 262, 258, 1510760, 1511432⟩,
  ⟨287, 262, 258, 1515760, 1516432⟩,
  ⟨288, 262, 258, 1520760, 1532920⟩,
  ⟨291, 267, 271, 32920, 45080⟩,
  ⟨292, 267, 271, 78008, 79192⟩,
  ⟨290, 267, 271, 93912, 96120⟩,
  ⟨291, 267, 271, 532920, 545080⟩,
  ⟨291, 267, 271, 1032920, 1045080⟩,
  ⟨292, 267, 271, 1078008, 1079192⟩,
  ⟨291, 267, 271, 1532920, 1545080⟩,
  ⟨294, 271, 275, 23094, 35254⟩,
  ⟨291, 271, 275, 48230, 60390⟩,
  ⟨292, 271, 275, 82342, 83526⟩,
  ⟨295, 271, 275, 87342, 88526⟩,
  ⟨290, 271, 275, 99270, 101478⟩,
  ⟨293, 271, 275, 104270, 106478⟩,
  ⟨294, 271, 275, 523094, 535254⟩,
  ⟨291, 271, 275, 548230, 560390⟩,
  ⟨294, 271, 275, 1023094, 1035254⟩,
  ⟨291, 271, 275, 1048230, 1060390⟩,
  ⟨292, 271, 275, 1082342, 1083526⟩,
  ⟨295, 271, 275, 1087342, 1088526⟩,
  ⟨294, 271, 275, 1523094, 1535254⟩,
  ⟨291, 271, 275, 1548230, 1560390⟩,
  ⟨298, 275, 277, 8281, 12537⟩,
  ⟨296, 275, 277, 27611, 29819⟩,
  ⟨300, 275, 277, 37123, 37795⟩,
  ⟨298, 275, 277, 1008281, 1012537⟩,
  ⟨296, 275, 277, 1027611, 1029819⟩,
  ⟨300, 275, 277, 1037123, 1037795⟩,
  ⟨299, 275, 280, 17480, 18152⟩,
  ⟨297, 275, 280, 33404, 35612⟩,
  ⟨294, 275, 280, 38404, 50564⟩,
  ⟨291, 275, 280, 63540, 75700⟩,
  ⟨292, 275, 280, 86676, 87860⟩,
  ⟨295, 275, 280, 91676, 92860⟩,
  ⟨301, 275, 280, 96676, 97860⟩,
  ⟨290, 275, 280, 104628, 106836⟩,
  ⟨293, 275, 280, 109628, 111836⟩,
  ⟨294, 275, 280, 538404, 550564⟩,
  ⟨291, 275, 280, 563540, 575700⟩,
  ⟨299, 275, 280, 1017480, 1018152⟩,
  ⟨297, 275, 280, 1033404, 1035612⟩,
  ⟨294, 275, 280, 1038404, 1050564⟩,
  ⟨291, 275, 280, 1063540, 1075700⟩,
  ⟨292, 275, 280, 1086676, 1087860⟩,
  ⟨295, 275, 280, 1091676, 1092860⟩,
  ⟨301, 275, 280, 1096676, 1097860⟩,
  ⟨294, 275, 280, 1538404, 1550564⟩,
  ⟨291, 275, 280, 1563540, 1575700⟩,
  ⟨302, 280, 281, 9181, 15901⟩,
  ⟨302, 280, 281, 1009181, 1015901⟩,
  ⟨303, 280, 283, 14181, 20901⟩,
  ⟨303, 280, 283, 1014181, 1020901⟩,
  ⟨299, 280, 244, 21302, 21974⟩,
  ⟨297, 280, 244, 38762, 40970⟩,
  ⟨294, 280, 244, 53714, 65874⟩,
  ⟨306, 280, 244, 65874, 67058⟩,
  ⟨291, 280, 244, 78850, 91010⟩,
  ⟨292, 280, 244, 91010, 92194⟩,
  ⟨295, 280, 244, 96010, 97194⟩,
  ⟨301, 280, 244, 101010, 102194⟩,
  ⟨290, 280, 244, 109986, 112194⟩,
  ⟨293, 280, 244, 114986, 117194⟩,
  ⟨294, 280, 244, 553714, 565874⟩,
  ⟨304, 280, 244, 565874, 566546⟩,
  ⟨291, 280, 244, 578850, 591010⟩,
  ⟨305, 280, 244, 591010, 591682⟩,
  ⟨299, 280, 244, 1021302, 1021974⟩,
  ⟨297, 280, 244, 1038762, 1040970⟩,
  ⟨294, 280, 244, 1053714, 1065874⟩,
  ⟨306, 280, 244, 1065874, 1067058⟩,
  ⟨291, 280, 244, 1078850, 1091010⟩,
  ⟨292, 280, 244, 1091010, 1092194⟩,
  ⟨295, 280, 244, 1096010, 1097194⟩
]
def windows15 : List AutoTSN.Window := [
  ⟨301, 280, 244, 1101010, 1102194⟩,
  ⟨294, 280, 244, 1553714, 1565874⟩,
  ⟨304, 280, 244, 1565874, 1566546⟩,
  ⟨291, 280, 244, 1578850, 1591010⟩,
  ⟨305, 280, 244, 1591010, 1591682⟩,
  ⟨296, 280, 275, 22253, 24461⟩,
  ⟨300, 280, 275, 33301, 33973⟩,
  ⟨296, 280, 275, 1022253, 1024461⟩,
  ⟨300, 280, 275, 1033301, 1033973⟩,
  ⟨290, 269, 267, 88679, 90887⟩,
  ⟨293, 273, 271, 99037, 101245⟩,
  ⟨339, 316, 315, 102659, 104867⟩,
  ⟨318, 294, 293, 1000, 5256⟩,
  ⟨318, 294, 293, 1001000, 1005256⟩,
  ⟨323, 300, 298, 66277, 68485⟩,
  ⟨323, 300, 298, 1066277, 1068485⟩,
  ⟨332, 307, 306, 1000, 5256⟩,
  ⟨332, 307, 306, 1001000, 1005256⟩,
  ⟨337, 313, 311, 71277, 73485⟩,
  ⟨337, 313, 311, 1071277, 1073485⟩,
  ⟨341, 318, 315, 92659, 94867⟩,
  ⟨341, 318, 315, 1092659, 1094867⟩,
  ⟨313, 290, 289, 1000, 7720⟩,
  ⟨313, 290, 289, 1001000, 1007720⟩,
  ⟨314, 292, 289, 6000, 12720⟩,
  ⟨314, 292, 289, 1006000, 1012720⟩,
  ⟨327, 303, 302, 1000, 7720⟩,
  ⟨327, 303, 302, 1001000, 1007720⟩,
  ⟨328, 305, 302, 6000, 12720⟩,
  ⟨328, 305, 302, 1006000, 1012720⟩,
  ⟨345, 320, 319, 22466, 29186⟩,
  ⟨345, 320, 319, 1022466, 1029186⟩,
  ⟨346, 322, 319, 27466, 34186⟩,
  ⟨346, 322, 319, 1027466, 1034186⟩,
  ⟨351, 288, 284, 1000, 3208⟩,
  ⟨382, 288, 284, 3208, 11368⟩,
  ⟨349, 287, 284, 124374, 125558⟩,
  ⟨315, 291, 289, 78370, 90210⟩,
  ⟨315, 291, 289, 1078370, 1090210⟩,
  ⟨321, 296, 293, 54036, 65876⟩,
  ⟨321, 296, 293, 1054036, 1065876⟩,
  ⟨324, 301, 298, 39702, 51542⟩,
  ⟨324, 301, 298, 1039702, 1051542⟩,
  ⟨329, 304, 302, 25368, 37208⟩,
  ⟨329, 304, 302, 1025368, 1037208⟩,
  ⟨335, 309, 306, 30368, 42208⟩,
  ⟨335, 309, 306, 1030368, 1042208⟩,
  ⟨338, 314, 311, 44702, 56542⟩,
  ⟨338, 314, 311, 1044702, 1056542⟩,
  ⟨342, 317, 315, 59036, 70876⟩,
  ⟨342, 317, 315, 1059036, 1070876⟩,
  ⟨347, 321, 319, 83370, 95210⟩,
  ⟨347, 321, 319, 1083370, 1095210⟩,
  ⟨319, 297, 293, 18644, 25364⟩,
  ⟨319, 297, 293, 1018644, 1025364⟩,
  ⟨333, 310, 306, 4280, 11000⟩,
  ⟨333, 310, 306, 1004280, 1011000⟩,
  ⟨325, 285, 284, 1000, 1672⟩,
  ⟨343, 285, 284, 1672, 2344⟩,
  ⟨383, 285, 284, 2344, 4552⟩,
  ⟨326, 285, 284, 6000, 6672⟩,
  ⟨344, 285, 284, 6672, 7344⟩,
  ⟨311, 285, 284, 11000, 11672⟩,
  ⟨330, 285, 284, 11672, 13880⟩,
  ⟨316, 285, 284, 19464, 21672⟩,
  ⟨336, 285, 284, 25768, 30024⟩,
  ⟨322, 285, 284, 32488, 36744⟩,
  ⟨340, 285, 284, 36744, 38952⟩,
  ⟨350, 285, 284, 38952, 43208⟩,
  ⟨312, 285, 284, 43208, 43880⟩,
  ⟨380, 285, 284, 46786, 51042⟩,
  ⟨348, 285, 284, 51042, 59202⟩,
  ⟨325, 285, 284, 1001000, 1001672⟩,
  ⟨343, 285, 284, 1001672, 1002344⟩,
  ⟨383, 285, 284, 1002344, 1004552⟩,
  ⟨326, 285, 284, 1006000, 1006672⟩,
  ⟨344, 285, 284, 1006672, 1007344⟩,
  ⟨311, 285, 284, 1011000, 1011672⟩,
  ⟨330, 285, 284, 1011672, 1013880⟩,
  ⟨316, 285, 284, 1019464, 1021672⟩,
  ⟨312, 285, 284, 1043208, 1043880⟩,
  ⟨317, 295, 293, 36635, 38843⟩,
  ⟨317, 295, 293, 1036635, 1038843⟩,
  ⟨331, 308, 306, 20919, 23127⟩,
  ⟨331, 308, 306, 1020919, 1023127⟩,
  ⟨334, 286, 284, 18304, 25024⟩,
  ⟨320, 286, 284, 25024, 31744⟩,
  ⟨334, 286, 284, 1018304, 1025024⟩,
  ⟨320, 286, 284, 1025024, 1031744⟩,
  ⟨383, 284, 330, 7567, 7788⟩,
  ⟨382, 284, 330, 14383, 15199⟩,
  ⟨380, 284, 330, 54057, 54483⟩,
  ⟨383, 284, 330, 1007567, 1007788⟩,
  ⟨350, 284, 288, 46223, 50479⟩,
  ⟨348, 284, 287, 62217, 70377⟩,
  ⟨351, 284, 285, 6223, 8431⟩,
  ⟨313, 284, 285, 14582, 15254⟩,
  ⟨314, 284, 285, 19582, 20254⟩,
  ⟨327, 284, 285, 26048, 26720⟩,
  ⟨328, 284, 285, 31048, 31720⟩,
  ⟨345, 284, 285, 36048, 36720⟩,
  ⟨346, 284, 285, 41048, 41720⟩,
  ⟨331, 284, 285, 47584, 49792⟩,
  ⟨317, 284, 285, 52584, 54792⟩,
  ⟨329, 284, 285, 57584, 58768⟩,
  ⟨335, 284, 285, 62584, 63768⟩,
  ⟨324, 284, 285, 67584, 68768⟩,
  ⟨338, 284, 285, 72584, 73768⟩,
  ⟨321, 284, 285, 77584, 78768⟩,
  ⟨342, 284, 285, 82584, 83768⟩,
  ⟨323, 284, 285, 87584, 89792⟩,
  ⟨337, 284, 285, 92584, 94792⟩,
  ⟨315, 284, 285, 97584, 98768⟩,
  ⟨347, 284, 285, 102584, 103768⟩,
  ⟨341, 284, 285, 108608, 110816⟩,
  ⟨339, 284, 285, 118608, 120816⟩,
  ⟨349, 284, 285, 128608, 129792⟩,
  ⟨381, 284, 285, 146172, 148380⟩,
  ⟨379, 284, 285, 516958, 519166⟩,
  ⟨313, 284, 285, 1014582, 1015254⟩,
  ⟨314, 284, 285, 1019582, 1020254⟩,
  ⟨327, 284, 285, 1026048, 1026720⟩,
  ⟨328, 284, 285, 1031048, 1031720⟩,
  ⟨345, 284, 285, 1036048, 1036720⟩,
  ⟨346, 284, 285, 1041048, 1041720⟩,
  ⟨331, 284, 285, 1047584, 1049792⟩,
  ⟨317, 284, 285, 1052584, 1054792⟩,
  ⟨329, 284, 285, 1057584, 1058768⟩,
  ⟨335, 284, 285, 1062584, 1063768⟩,
  ⟨324, 284, 285, 1067584, 1068768⟩,
  ⟨338, 284, 285, 1072584, 1073768⟩,
  ⟨321, 284, 285, 1077584, 1078768⟩,
  ⟨342, 284, 285, 1082584, 1083768⟩,
  ⟨323, 284, 285, 1087584, 1089792⟩,
  ⟨337, 284, 285, 1092584, 1094792⟩,
  ⟨315, 284, 285, 1097584, 1098768⟩,
  ⟨347, 284, 285, 1102584, 1103768⟩,
  ⟨341, 284, 285, 1108608, 1110816⟩,
  ⟨379, 284, 285, 1516958, 1519166⟩,
  ⟨333, 284, 286, 29328, 36048⟩,
  ⟨319, 284, 286, 36048, 42768⟩,
  ⟨333, 284, 286, 1029328, 1036048⟩,
  ⟨319, 284, 286, 1036048, 1042768⟩,
  ⟨325, 284, 289, 4687, 5359⟩,
  ⟨326, 284, 289, 9687, 10359⟩,
  ⟨311, 284, 289, 14687, 15359⟩,
  ⟨316, 284, 289, 24687, 26895⟩,
  ⟨320, 284, 289, 34759, 35431⟩,
  ⟨322, 284, 289, 39759, 44015⟩,
  ⟨312, 284, 289, 46895, 47567⟩,
  ⟨325, 284, 289, 1004687, 1005359⟩,
  ⟨326, 284, 289, 1009687, 1010359⟩,
  ⟨311, 284, 289, 1014687, 1015359⟩,
  ⟨316, 284, 289, 1024687, 1026895⟩,
  ⟨320, 284, 289, 1034759, 1035431⟩,
  ⟨312, 284, 289, 1046895, 1047567⟩,
  ⟨343, 284, 319, 5359, 6031⟩,
  ⟨344, 284, 319, 10359, 11031⟩,
  ⟨330, 284, 319, 16895, 19103⟩,
  ⟨334, 284, 319, 28039, 28711⟩,
  ⟨336, 284, 319, 33039, 37295⟩,
  ⟨340, 284, 319, 41967, 44175⟩,
  ⟨343, 284, 319, 1005359, 1006031⟩,
  ⟨344, 284, 319, 1010359, 1011031⟩,
  ⟨330, 284, 319, 1016895, 1019103⟩,
  ⟨334, 284, 319, 1028039, 1028711⟩,
  ⟨311, 289, 290, 18509, 25229⟩,
  ⟨311, 289, 290, 1018509, 1025229⟩,
  ⟨312, 289, 292, 50717, 57437⟩,
  ⟨312, 289, 292, 1050717, 1057437⟩,
  ⟨313, 289, 284, 10760, 11432⟩,
  ⟨314, 289, 284, 15760, 16432⟩,
  ⟨327, 289, 284, 22226, 22898⟩,
  ⟨328, 289, 284, 27226, 27898⟩,
  ⟨319, 289, 284, 32226, 32898⟩,
  ⟨317, 289, 284, 47226, 49434⟩,
  ⟨329, 289, 284, 53250, 54434⟩,
  ⟨324, 289, 284, 63250, 64434⟩,
  ⟨321, 289, 284, 73250, 74434⟩,
  ⟨323, 289, 284, 82226, 84434⟩,
  ⟨315, 289, 284, 93250, 94434⟩,
  ⟨313, 289, 284, 1010760, 1011432⟩,
  ⟨314, 289, 284, 1015760, 1016432⟩,
  ⟨327, 289, 284, 1022226, 1022898⟩,
  ⟨328, 289, 284, 1027226, 1027898⟩,
  ⟨319, 289, 284, 1032226, 1032898⟩,
  ⟨317, 289, 284, 1047226, 1049434⟩,
  ⟨329, 289, 284, 1053250, 1054434⟩,
  ⟨324, 289, 284, 1063250, 1064434⟩,
  ⟨321, 289, 284, 1073250, 1074434⟩,
  ⟨323, 289, 284, 1082226, 1084434⟩,
  ⟨315, 289, 284, 1093250, 1094434⟩,
  ⟨325, 289, 293, 8509, 9181⟩,
  ⟨326, 289, 293, 13509, 14181⟩,
  ⟨316, 289, 293, 30045, 32253⟩,
  ⟨320, 289, 293, 38581, 39253⟩,
  ⟨322, 289, 293, 47165, 51421⟩,
  ⟨325, 289, 293, 1008509, 1009181⟩,
  ⟨326, 289, 293, 1013509, 1014181⟩,
  ⟨316, 289, 293, 1030045, 1032253⟩
]
def windows16 : List AutoTSN.Window := [
  ⟨320, 289, 293, 1038581, 1039253⟩,
  ⟨318, 293, 295, 8281, 12537⟩,
  ⟨316, 293, 295, 35403, 37611⟩,
  ⟨320, 293, 295, 42403, 43075⟩,
  ⟨318, 293, 295, 1008281, 1012537⟩,
  ⟨316, 293, 295, 1035403, 1037611⟩,
  ⟨320, 293, 295, 1042403, 1043075⟩,
  ⟨327, 293, 289, 18404, 19076⟩,
  ⟨328, 293, 289, 23404, 24076⟩,
  ⟨319, 293, 289, 28404, 29076⟩,
  ⟨317, 293, 289, 41868, 44076⟩,
  ⟨329, 293, 289, 48916, 50100⟩,
  ⟨324, 293, 289, 58916, 60100⟩,
  ⟨321, 293, 289, 68916, 70100⟩,
  ⟨323, 293, 289, 76868, 79076⟩,
  ⟨327, 293, 289, 1018404, 1019076⟩,
  ⟨328, 293, 289, 1023404, 1024076⟩,
  ⟨319, 293, 289, 1028404, 1029076⟩,
  ⟨317, 293, 289, 1041868, 1044076⟩,
  ⟨329, 293, 289, 1048916, 1050100⟩,
  ⟨324, 293, 289, 1058916, 1060100⟩,
  ⟨321, 293, 289, 1068916, 1070100⟩,
  ⟨323, 293, 289, 1076868, 1079076⟩,
  ⟨325, 293, 298, 12331, 13003⟩,
  ⟨326, 293, 298, 17331, 18003⟩,
  ⟨322, 293, 298, 54571, 58827⟩,
  ⟨325, 293, 298, 1012331, 1013003⟩,
  ⟨326, 293, 298, 1017331, 1018003⟩,
  ⟨322, 298, 299, 61977, 66233⟩,
  ⟨327, 298, 293, 14582, 15254⟩,
  ⟨328, 298, 293, 19582, 20254⟩,
  ⟨329, 298, 293, 44582, 45766⟩,
  ⟨324, 298, 293, 54582, 55766⟩,
  ⟨323, 298, 293, 71510, 73718⟩,
  ⟨327, 298, 293, 1014582, 1015254⟩,
  ⟨328, 298, 293, 1019582, 1020254⟩,
  ⟨329, 298, 293, 1044582, 1045766⟩,
  ⟨324, 298, 293, 1054582, 1055766⟩,
  ⟨323, 298, 293, 1071510, 1073718⟩,
  ⟨325, 298, 302, 16153, 16825⟩,
  ⟨326, 298, 302, 21153, 21825⟩,
  ⟨325, 298, 302, 1016153, 1016825⟩,
  ⟨326, 298, 302, 1021153, 1021825⟩,
  ⟨325, 302, 303, 19975, 26695⟩,
  ⟨325, 302, 303, 1019975, 1026695⟩,
  ⟨326, 302, 305, 24975, 31695⟩,
  ⟨326, 302, 305, 1024975, 1031695⟩,
  ⟨327, 302, 298, 10760, 11432⟩,
  ⟨328, 302, 298, 15760, 16432⟩,
  ⟨329, 302, 298, 40248, 41432⟩,
  ⟨327, 302, 298, 1010760, 1011432⟩,
  ⟨328, 302, 298, 1015760, 1016432⟩,
  ⟨329, 302, 298, 1040248, 1041432⟩,
  ⟨332, 306, 308, 8281, 12537⟩,
  ⟨330, 306, 308, 38327, 40535⟩,
  ⟨334, 306, 308, 43327, 43999⟩,
  ⟨332, 306, 308, 1008281, 1012537⟩,
  ⟨330, 306, 308, 1038327, 1040535⟩,
  ⟨334, 306, 308, 1043327, 1043999⟩,
  ⟨333, 306, 311, 14040, 14712⟩,
  ⟨331, 306, 311, 26152, 28360⟩,
  ⟨335, 306, 311, 45248, 46432⟩,
  ⟨333, 306, 311, 1014040, 1014712⟩,
  ⟨331, 306, 311, 1026152, 1028360⟩,
  ⟨335, 306, 311, 1045248, 1046432⟩,
  ⟨336, 311, 312, 55257, 59513⟩,
  ⟨330, 311, 306, 32969, 35177⟩,
  ⟨334, 311, 306, 39505, 40177⟩,
  ⟨330, 311, 306, 1032969, 1035177⟩,
  ⟨334, 311, 306, 1039505, 1040177⟩,
  ⟨333, 311, 315, 17862, 18534⟩,
  ⟨331, 311, 315, 31510, 33718⟩,
  ⟨335, 311, 315, 49582, 50766⟩,
  ⟨338, 311, 315, 59582, 60766⟩,
  ⟨337, 311, 315, 76510, 78718⟩,
  ⟨333, 311, 315, 1017862, 1018534⟩,
  ⟨331, 311, 315, 1031510, 1033718⟩,
  ⟨335, 311, 315, 1049582, 1050766⟩,
  ⟨338, 311, 315, 1059582, 1060766⟩,
  ⟨337, 311, 315, 1076510, 1078718⟩,
  ⟨340, 315, 316, 52683, 54891⟩,
  ⟨330, 315, 311, 27611, 29819⟩,
  ⟨334, 315, 311, 35683, 36355⟩,
  ⟨336, 315, 311, 47851, 52107⟩,
  ⟨330, 315, 311, 1027611, 1029819⟩,
  ⟨334, 315, 311, 1035683, 1036355⟩,
  ⟨333, 315, 319, 21684, 22356⟩,
  ⟨331, 315, 319, 36868, 39076⟩,
  ⟨335, 315, 319, 53916, 55100⟩,
  ⟨338, 315, 319, 63916, 65100⟩,
  ⟨342, 315, 319, 73916, 75100⟩,
  ⟨337, 315, 319, 81868, 84076⟩,
  ⟨341, 315, 319, 97892, 100100⟩,
  ⟨339, 315, 319, 107892, 110100⟩,
  ⟨333, 315, 319, 1021684, 1022356⟩,
  ⟨331, 315, 319, 1036868, 1039076⟩,
  ⟨335, 315, 319, 1053916, 1055100⟩,
  ⟨338, 315, 319, 1063916, 1065100⟩,
  ⟨342, 315, 319, 1073916, 1075100⟩,
  ⟨337, 315, 319, 1081868, 1084076⟩,
  ⟨341, 315, 319, 1097892, 1100100⟩,
  ⟨343, 319, 320, 9181, 15901⟩,
  ⟨343, 319, 320, 1009181, 1015901⟩,
  ⟨344, 319, 322, 14181, 20901⟩,
  ⟨344, 319, 322, 1014181, 1020901⟩,
  ⟨333, 319, 284, 25506, 26178⟩,
  ⟨345, 319, 284, 32226, 32898⟩,
  ⟨346, 319, 284, 37226, 37898⟩,
  ⟨331, 319, 284, 42226, 44434⟩,
  ⟨335, 319, 284, 58250, 59434⟩,
  ⟨338, 319, 284, 68250, 69434⟩,
  ⟨342, 319, 284, 78250, 79434⟩,
  ⟨337, 319, 284, 87226, 89434⟩,
  ⟨347, 319, 284, 98250, 99434⟩,
  ⟨341, 319, 284, 103250, 105458⟩,
  ⟨339, 319, 284, 113250, 115458⟩,
  ⟨333, 319, 284, 1025506, 1026178⟩,
  ⟨345, 319, 284, 1032226, 1032898⟩,
  ⟨346, 319, 284, 1037226, 1037898⟩,
  ⟨331, 319, 284, 1042226, 1044434⟩,
  ⟨335, 319, 284, 1058250, 1059434⟩,
  ⟨338, 319, 284, 1068250, 1069434⟩,
  ⟨342, 319, 284, 1078250, 1079434⟩,
  ⟨337, 319, 284, 1087226, 1089434⟩,
  ⟨347, 319, 284, 1098250, 1099434⟩,
  ⟨341, 319, 284, 1103250, 1105458⟩,
  ⟨330, 319, 315, 22253, 24461⟩,
  ⟨334, 319, 315, 31861, 32533⟩,
  ⟨336, 319, 315, 40445, 44701⟩,
  ⟨340, 319, 315, 47325, 49533⟩,
  ⟨330, 319, 315, 1022253, 1024461⟩,
  ⟨334, 319, 315, 1031861, 1032533⟩,
  ⟨353, 331, 323, 1000, 1221⟩,
  ⟨369, 331, 323, 1221, 1442⟩,
  ⟨365, 331, 323, 1442, 1663⟩,
  ⟨377, 331, 323, 58003, 58224⟩,
  ⟨373, 331, 323, 74857, 75078⟩,
  ⟨357, 331, 323, 108082, 108303⟩,
  ⟨361, 331, 323, 125425, 125646⟩,
  ⟨381, 331, 323, 125646, 125867⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1 ++ windows2 ++ windows3 ++ windows4 ++ windows5 ++ windows6 ++ windows7 ++ windows8 ++ windows9 ++ windows10 ++ windows11 ++ windows12 ++ windows13 ++ windows14 ++ windows15 ++ windows16

def ports0 : List AutoTSN.Port := [
  -- DS-1A-p5
  { src := 323, dst := 324, base := 0, entries := [⟨0, 3479, 127⟩, ⟨3479, 4713, 0⟩, ⟨4713, 4934, 128⟩, ⟨4934, 37255, 127⟩, ⟨37255, 38489, 0⟩, ⟨38489, 39305, 128⟩, ⟨39305, 42255, 127⟩, ⟨42255, 43489, 0⟩, ⟨43489, 44305, 128⟩, ⟨44305, 47255, 127⟩, ⟨47255, 48489, 0⟩, ⟨48489, 49305, 128⟩, ⟨49305, 56656, 127⟩, ⟨56656, 57890, 0⟩, ⟨57890, 58111, 128⟩, ⟨58111, 76894, 127⟩, ⟨76894, 78128, 0⟩, ⟨78128, 78349, 128⟩, ⟨78349, 110119, 127⟩, ⟨110119, 111353, 0⟩, ⟨111353, 111574, 128⟩, ⟨111574, 127683, 127⟩, ⟨127683, 128917, 0⟩, ⟨128917, 129138, 128⟩, ⟨129138, 153584, 127⟩, ⟨153584, 154818, 0⟩, ⟨154818, 155634, 128⟩, ⟨155634, 1056656, 127⟩, ⟨1056656, 1057890, 0⟩, ⟨1057890, 1058111, 128⟩, ⟨1058111, 2000000, 127⟩] },
  -- DS-1A-p2
  { src := 323, dst := 325, base := 0, entries := [⟨0, 3258, 127⟩, ⟨3258, 4492, 0⟩, ⟨4492, 4713, 128⟩, ⟨4713, 60040, 127⟩, ⟨60040, 61274, 0⟩, ⟨61274, 61495, 128⟩, ⟨61495, 127462, 127⟩, ⟨127462, 128696, 0⟩, ⟨128696, 128917, 128⟩, ⟨128917, 2000000, 127⟩] },
  -- DS-1A-p3
  { src := 323, dst := 0, base := 0, entries := [⟨0, 3037, 127⟩, ⟨3037, 4271, 0⟩, ⟨4271, 4492, 128⟩, ⟨4492, 44977, 127⟩, ⟨44977, 46211, 0⟩, ⟨46211, 46432, 128⟩, ⟨46432, 1044977, 127⟩, ⟨1044977, 1046211, 0⟩, ⟨1046211, 1046432, 128⟩, ⟨1046432, 2000000, 127⟩] },
  -- DS-1A-p1
  { src := 323, dst := 331, base := 0, entries := [⟨0, 32019, 127⟩, ⟨32019, 33253, 0⟩, ⟨33253, 33679, 128⟩, ⟨33679, 50535, 127⟩, ⟨50535, 51769, 0⟩, ⟨51769, 52195, 128⟩, ⟨52195, 55535, 127⟩, ⟨55535, 56769, 0⟩, ⟨56769, 57195, 128⟩, ⟨57195, 71103, 127⟩, ⟨71103, 72337, 0⟩, ⟨72337, 72763, 128⟩, ⟨72763, 518737, 127⟩, ⟨518737, 519971, 0⟩, ⟨519971, 520397, 128⟩, ⟨520397, 1006357, 127⟩, ⟨1006357, 1007591, 0⟩, ⟨1007591, 1008017, 128⟩, ⟨1008017, 1013609, 127⟩, ⟨1013609, 1014843, 0⟩, ⟨1014843, 1015269, 128⟩, ⟨1015269, 1035683, 127⟩, ⟨1035683, 1036917, 0⟩, ⟨1036917, 1037343, 128⟩, ⟨1037343, 2000000, 127⟩] },
  -- DS-1B-p7
  { src := 324, dst := 323, base := 0, entries := [⟨0, 28493, 127⟩, ⟨28493, 29727, 0⟩, ⟨29727, 30153, 128⟩, ⟨30153, 41656, 127⟩, ⟨41656, 42890, 0⟩, ⟨42890, 43111, 128⟩, ⟨43111, 52009, 127⟩, ⟨52009, 53243, 0⟩, ⟨53243, 53669, 128⟩, ⟨53669, 67577, 127⟩, ⟨67577, 68811, 0⟩, ⟨68811, 69237, 128⟩, ⟨69237, 1010083, 127⟩, ⟨1010083, 1011317, 0⟩, ⟨1011317, 1011743, 128⟩, ⟨1011743, 1041656, 127⟩, ⟨1041656, 1042890, 0⟩, ⟨1042890, 1043111, 128⟩, ⟨1043111, 2000000, 127⟩] },
  -- DS-1B-p2
  { src := 324, dst := 326, base := 0, entries := [⟨0, 6800, 127⟩, ⟨6800, 8034, 0⟩, ⟨8034, 8255, 128⟩, ⟨8255, 80215, 127⟩, ⟨80215, 81449, 0⟩, ⟨81449, 81670, 128⟩, ⟨81670, 131004, 127⟩, ⟨131004, 132238, 0⟩, ⟨132238, 132459, 128⟩, ⟨132459, 2000000, 127⟩] },
  -- DS-1B-p5
  { src := 324, dst := 42, base := 0, entries := [⟨0, 59977, 127⟩, ⟨59977, 61211, 0⟩, ⟨61211, 61432, 128⟩, ⟨61432, 113440, 127⟩, ⟨113440, 114674, 0⟩, ⟨114674, 114895, 128⟩, ⟨114895, 1059977, 127⟩, ⟨1059977, 1061211, 0⟩, ⟨1061211, 1061432, 128⟩, ⟨1061432, 2000000, 127⟩] },
  -- DS-1B-p1
  { src := 324, dst := 332, base := 0, entries := [⟨0, 21231, 127⟩, ⟨21231, 22465, 0⟩, ⟨22465, 23281, 128⟩, ⟨23281, 29463, 127⟩, ⟨29463, 30697, 0⟩, ⟨30697, 31513, 128⟩, ⟨31513, 41171, 127⟩, ⟨41171, 42405, 0⟩, ⟨42405, 43221, 128⟩, ⟨43221, 46171, 127⟩, ⟨46171, 47405, 0⟩, ⟨47405, 48221, 128⟩, ⟨48221, 51171, 127⟩, ⟨51171, 52405, 0⟩, ⟨52405, 53221, 128⟩, ⟨53221, 121212, 127⟩, ⟨121212, 122446, 0⟩, ⟨122446, 123262, 128⟩, ⟨123262, 133937, 127⟩, ⟨133937, 135171, 0⟩, ⟨135171, 135987, 128⟩, ⟨135987, 157500, 127⟩, ⟨157500, 158734, 0⟩, ⟨158734, 159550, 128⟩, ⟨159550, 2000000, 127⟩] },
  -- DS-2A-p0
  { src := 325, dst := 323, base := 0, entries := [⟨0, 33139, 127⟩, ⟨33139, 34373, 0⟩, ⟨34373, 35189, 128⟩, ⟨35189, 38139, 127⟩, ⟨38139, 39373, 0⟩, ⟨39373, 40189, 128⟩, ⟨40189, 46809, 127⟩, ⟨46809, 48043, 0⟩, ⟨48043, 48469, 128⟩, ⟨48469, 149468, 127⟩, ⟨149468, 150702, 0⟩, ⟨150702, 151518, 128⟩, ⟨151518, 515011, 127⟩, ⟨515011, 516245, 0⟩, ⟨516245, 516671, 128⟩, ⟨516671, 1031957, 127⟩, ⟨1031957, 1033191, 0⟩, ⟨1033191, 1033617, 128⟩, ⟨1033617, 2000000, 127⟩] },
  -- DS-2A-p1
  { src := 325, dst := 326, base := 0, entries := [⟨0, 100180, 127⟩, ⟨100180, 101414, 0⟩, ⟨101414, 101635, 128⟩, ⟨101635, 1100180, 127⟩, ⟨1100180, 1101414, 0⟩, ⟨1101414, 1101635, 128⟩, ⟨1101635, 2000000, 127⟩] },
  -- DS-2A-p2
  { src := 325, dst := 327, base := 0, entries := [⟨0, 6779, 127⟩, ⟨6779, 8013, 0⟩, ⟨8013, 8234, 128⟩, ⟨8234, 63561, 127⟩, ⟨63561, 64795, 0⟩, ⟨64795, 65016, 128⟩, ⟨65016, 2000000, 127⟩] },
  -- DS-2A-p3
  { src := 325, dst := 84, base := 0, entries := [⟨0, 130983, 127⟩, ⟨130983, 132217, 0⟩, ⟨132217, 132438, 128⟩, ⟨132438, 512353, 127⟩, ⟨512353, 513587, 0⟩, ⟨513587, 513808, 128⟩, ⟨513808, 1512353, 127⟩, ⟨1512353, 1513587, 0⟩, ⟨1513587, 1513808, 128⟩, ⟨1513808, 2000000, 127⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- DS-2B-p0
  { src := 326, dst := 324, base := 0, entries := [⟨0, 17115, 127⟩, ⟨17115, 18349, 0⟩, ⟨18349, 19165, 128⟩, ⟨19165, 25347, 127⟩, ⟨25347, 26581, 0⟩, ⟨26581, 27397, 128⟩, ⟨27397, 48283, 127⟩, ⟨48283, 49517, 0⟩, ⟨49517, 49943, 128⟩, ⟨49943, 63851, 127⟩, ⟨63851, 65085, 0⟩, ⟨65085, 65511, 128⟩, ⟨65511, 117096, 127⟩, ⟨117096, 118330, 0⟩, ⟨118330, 119146, 128⟩, ⟨119146, 1006357, 127⟩, ⟨1006357, 1007591, 0⟩, ⟨1007591, 1008017, 128⟩, ⟨1008017, 2000000, 127⟩] },
  -- DS-2B-p3
  { src := 326, dst := 325, base := 0, entries := [⟨0, 509032, 127⟩, ⟨509032, 510266, 0⟩, ⟨510266, 510487, 128⟩, ⟨510487, 1509032, 127⟩, ⟨1509032, 1510266, 0⟩, ⟨1510266, 1510487, 128⟩, ⟨1510487, 2000000, 127⟩] },
  -- DS-2B-p2
  { src := 326, dst := 328, base := 0, entries := [⟨0, 83736, 127⟩, ⟨83736, 84970, 0⟩, ⟨84970, 85191, 128⟩, ⟨85191, 134525, 127⟩, ⟨134525, 135759, 0⟩, ⟨135759, 135980, 128⟩, ⟨135980, 2000000, 127⟩] },
  -- DS-2B-p1
  { src := 326, dst := 122, base := 0, entries := [⟨0, 10321, 127⟩, ⟨10321, 11555, 0⟩, ⟨11555, 11776, 128⟩, ⟨11776, 103501, 127⟩, ⟨103501, 104735, 0⟩, ⟨104735, 104956, 128⟩, ⟨104956, 1103501, 127⟩, ⟨1103501, 1104735, 0⟩, ⟨1104735, 1104956, 128⟩, ⟨1104956, 2000000, 127⟩] },
  -- DS-3A-p0
  { src := 327, dst := 325, base := 0, entries := [⟨0, 29023, 127⟩, ⟨29023, 30257, 0⟩, ⟨30257, 31073, 128⟩, ⟨31073, 43083, 127⟩, ⟨43083, 44317, 0⟩, ⟨44317, 44743, 128⟩, ⟨44743, 145352, 127⟩, ⟨145352, 146586, 0⟩, ⟨146586, 147402, 128⟩, ⟨147402, 511285, 127⟩, ⟨511285, 512519, 0⟩, ⟨512519, 512945, 128⟩, ⟨512945, 2000000, 127⟩] },
  -- DS-3A-p1
  { src := 327, dst := 328, base := 0, entries := [⟨0, 78122, 127⟩, ⟨78122, 79356, 0⟩, ⟨79356, 79577, 128⟩, ⟨79577, 1078122, 127⟩, ⟨1078122, 1079356, 0⟩, ⟨1079356, 1079577, 128⟩, ⟨1079577, 2000000, 127⟩] },
  -- DS-3A-p2
  { src := 327, dst := 329, base := 0, entries := [⟨0, 67082, 127⟩, ⟨67082, 68316, 0⟩, ⟨68316, 68537, 128⟩, ⟨68537, 2000000, 127⟩] },
  -- DS-3A-p3
  { src := 327, dst := 161, base := 0, entries := [⟨0, 10300, 127⟩, ⟨10300, 11534, 0⟩, ⟨11534, 11755, 128⟩, ⟨11755, 79157, 127⟩, ⟨79157, 80391, 0⟩, ⟨80391, 80612, 128⟩, ⟨80612, 1079157, 127⟩, ⟨1079157, 1080391, 0⟩, ⟨1080391, 1080612, 128⟩, ⟨1080612, 2000000, 127⟩] },
  -- DS-3B-p0
  { src := 328, dst := 326, base := 0, entries := [⟨0, 21231, 127⟩, ⟨21231, 22465, 0⟩, ⟨22465, 23281, 128⟩, ⟨23281, 44557, 127⟩, ⟨44557, 45791, 0⟩, ⟨45791, 46217, 128⟩, ⟨46217, 60125, 127⟩, ⟨60125, 61359, 0⟩, ⟨61359, 61785, 128⟩, ⟨61785, 112980, 127⟩, ⟨112980, 114214, 0⟩, ⟨114214, 115030, 128⟩, ⟨115030, 2000000, 127⟩] },
  -- DS-3B-p3
  { src := 328, dst := 327, base := 0, entries := [⟨0, 75836, 127⟩, ⟨75836, 77070, 0⟩, ⟨77070, 77291, 128⟩, ⟨77291, 1075836, 127⟩, ⟨1075836, 1077070, 0⟩, ⟨1077070, 1077291, 128⟩, ⟨1077291, 2000000, 127⟩] },
  -- DS-3B-p2
  { src := 328, dst := 330, base := 0, entries := [⟨0, 138046, 127⟩, ⟨138046, 139280, 0⟩, ⟨139280, 139501, 128⟩, ⟨139501, 2000000, 127⟩] },
  -- DS-3B-p1
  { src := 328, dst := 202, base := 0, entries := [⟨0, 81443, 127⟩, ⟨81443, 82677, 0⟩, ⟨82677, 82898, 128⟩, ⟨82898, 87257, 127⟩, ⟨87257, 88491, 0⟩, ⟨88491, 88712, 128⟩, ⟨88712, 1081443, 127⟩, ⟨1081443, 1082677, 0⟩, ⟨1082677, 1082898, 128⟩, ⟨1082898, 2000000, 127⟩] },
  -- DS-4A-p0
  { src := 329, dst := 327, base := 0, entries := [⟨0, 39357, 127⟩, ⟨39357, 40591, 0⟩, ⟨40591, 41017, 128⟩, ⟨41017, 141236, 127⟩, ⟨141236, 142470, 0⟩, ⟨142470, 143286, 128⟩, ⟨143286, 2000000, 127⟩] },
  -- DS-4A-p1
  { src := 329, dst := 330, base := 0, entries := [⟨0, 509032, 127⟩, ⟨509032, 510266, 0⟩, ⟨510266, 510487, 128⟩, ⟨510487, 1509032, 127⟩, ⟨1509032, 1510266, 0⟩, ⟨1510266, 1510487, 128⟩, ⟨1510487, 2000000, 127⟩] },
  -- DS-4A-p3
  { src := 329, dst := 244, base := 0, entries := [⟨0, 13025, 127⟩, ⟨13025, 14259, 0⟩, ⟨14259, 14480, 128⟩, ⟨14480, 70603, 127⟩, ⟨70603, 71837, 0⟩, ⟨71837, 72058, 128⟩, ⟨72058, 1013025, 127⟩, ⟨1013025, 1014259, 0⟩, ⟨1014259, 1014480, 128⟩, ⟨1014480, 2000000, 127⟩] },
  -- DS-4B-p0
  { src := 330, dst := 328, base := 0, entries := [⟨0, 17115, 127⟩, ⟨17115, 18349, 0⟩, ⟨18349, 19165, 128⟩, ⟨19165, 56399, 127⟩, ⟨56399, 57633, 0⟩, ⟨57633, 58059, 128⟩, ⟨58059, 2000000, 127⟩] },
  -- DS-4B-p3
  { src := 330, dst := 329, base := 0, entries := [⟨0, 9704, 127⟩, ⟨9704, 10938, 0⟩, ⟨10938, 11159, 128⟩, ⟨11159, 1009704, 127⟩, ⟨1009704, 1010938, 0⟩, ⟨1010938, 1011159, 128⟩, ⟨1011159, 2000000, 127⟩] },
  -- DS-4B-p1
  { src := 330, dst := 284, base := 0, entries := [⟨0, 141567, 127⟩, ⟨141567, 142801, 0⟩, ⟨142801, 143022, 128⟩, ⟨143022, 512353, 127⟩, ⟨512353, 513587, 0⟩, ⟨513587, 513808, 128⟩, ⟨513808, 1512353, 127⟩, ⟨1512353, 1513587, 0⟩, ⟨1513587, 1513808, 128⟩, ⟨1513808, 2000000, 127⟩] },
  -- L1-CAM-4-p1
  { src := 20, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L1-CAM-6-p0
  { src := 30, dst := 29, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- L1-CAM-7-p0
  { src := 35, dst := 34, base := 0, entries := [⟨0, 6345, 127⟩, ⟨6345, 18681, 0⟩, ⟨18681, 30841, 128⟩, ⟨30841, 506345, 127⟩, ⟨506345, 518681, 0⟩, ⟨518681, 530841, 128⟩, ⟨530841, 1006345, 127⟩, ⟨1006345, 1018681, 0⟩, ⟨1018681, 1030841, 128⟩, ⟨1030841, 1506345, 127⟩, ⟨1506345, 1518681, 0⟩, ⟨1518681, 1530841, 128⟩, ⟨1530841, 2000000, 127⟩] },
  -- L1-DRV-1A-p1
  { src := 6, dst := 5, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-DRV-1B-p1
  { src := 8, dst := 5, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L1-DRV-2-p0
  { src := 11, dst := 9, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-DRV-3-p0
  { src := 16, dst := 14, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-DRV-5-p1
  { src := 26, dst := 24, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-DRV-8A-p0
  { src := 39, dst := 38, base := 0, entries := [⟨0, 428216, 127⟩, ⟨428216, 551576, 0⟩, ⟨551576, 558296, 128⟩, ⟨558296, 1428216, 127⟩, ⟨1428216, 1551576, 0⟩, ⟨1551576, 1558296, 128⟩, ⟨1558296, 2000000, 127⟩] },
  -- L1-DRV-8B-p0
  { src := 41, dst := 38, base := 0, entries := [⟨0, 16000, 0⟩, ⟨16000, 22720, 128⟩, ⟨22720, 892640, 127⟩, ⟨892640, 1016000, 0⟩, ⟨1016000, 1022720, 128⟩, ⟨1022720, 1892640, 127⟩, ⟨1892640, 2000000, 0⟩] },
  -- L1-EDGE-p0
  { src := 4, dst := 0, base := 0, entries := [⟨0, 21012, 127⟩, ⟨21012, 33348, 0⟩, ⟨33348, 41508, 128⟩, ⟨41508, 91695, 127⟩, ⟨91695, 104031, 0⟩, ⟨104031, 106239, 128⟩, ⟨106239, 2000000, 127⟩] },
  -- L1-HMI-p1
  { src := 3, dst := 0, base := 0, entries := [⟨0, 97684, 127⟩, ⟨97684, 110020, 0⟩, ⟨110020, 111204, 128⟩, ⟨111204, 2000000, 127⟩] },
  -- L1-IO-1-p1
  { src := 7, dst := 5, base := 0, entries := [⟨0, 44464, 0⟩, ⟨44464, 56304, 128⟩, ⟨56304, 921104, 127⟩, ⟨921104, 1044464, 0⟩, ⟨1044464, 1056304, 128⟩, ⟨1056304, 1921104, 127⟩, ⟨1921104, 2000000, 0⟩] },
  -- L1-IO-2-p1
  { src := 12, dst := 9, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-IO-3-p1
  { src := 17, dst := 14, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-IO-4-p0
  { src := 22, dst := 19, base := 0, entries := [⟨0, 12366, 0⟩, ⟨12366, 24206, 128⟩, ⟨24206, 889006, 127⟩, ⟨889006, 1012366, 0⟩, ⟨1012366, 1024206, 128⟩, ⟨1024206, 1889006, 127⟩, ⟨1889006, 2000000, 0⟩] },
  -- L1-IO-5-p0
  { src := 27, dst := 24, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L1-IO-6-p0
  { src := 32, dst := 29, base := 0, entries := [⟨0, 43812, 0⟩, ⟨43812, 55652, 128⟩, ⟨55652, 920452, 127⟩, ⟨920452, 1043812, 0⟩, ⟨1043812, 1055652, 128⟩, ⟨1055652, 1920452, 127⟩, ⟨1920452, 2000000, 0⟩] },
  -- L1-IO-7-p0
  { src := 37, dst := 34, base := 0, entries := [⟨0, 65706, 0⟩, ⟨65706, 77546, 128⟩, ⟨77546, 942346, 127⟩, ⟨942346, 1065706, 0⟩, ⟨1065706, 1077546, 128⟩, ⟨1077546, 1942346, 127⟩, ⟨1942346, 2000000, 0⟩] },
  -- L1-IO-8-p0
  { src := 40, dst := 38, base := 0, entries := [⟨0, 75040, 0⟩, ⟨75040, 86880, 128⟩, ⟨86880, 951680, 127⟩, ⟨951680, 1075040, 0⟩, ⟨1075040, 1086880, 128⟩, ⟨1086880, 1951680, 127⟩, ⟨1951680, 2000000, 0⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- L1-LC-4-p1
  { src := 23, dst := 19, base := 0, entries := [⟨0, 24022, 0⟩, ⟨24022, 30742, 128⟩, ⟨30742, 900662, 127⟩, ⟨900662, 1024022, 0⟩, ⟨1024022, 1030742, 128⟩, ⟨1030742, 1900662, 127⟩, ⟨1900662, 2000000, 0⟩] },
  -- L1-LC-6-p0
  { src := 33, dst := 29, base := 0, entries := [⟨0, 62004, 0⟩, ⟨62004, 68724, 128⟩, ⟨68724, 938644, 127⟩, ⟨938644, 1062004, 0⟩, ⟨1062004, 1068724, 128⟩, ⟨1068724, 1938644, 127⟩, ⟨1938644, 2000000, 0⟩] },
  -- L1-PLC-p2
  { src := 1, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 1672, 128⟩, ⟨1672, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 13880, 0⟩, ⟨13880, 16760, 128⟩, ⟨16760, 19464, 0⟩, ⟨19464, 21672, 128⟩, ⟨21672, 24744, 0⟩, ⟨24744, 37320, 128⟩, ⟨37320, 42832, 0⟩, ⟨42832, 51504, 128⟩, ⟨51504, 984408, 127⟩, ⟨984408, 996744, 0⟩, ⟨996744, 1001672, 128⟩, ⟨1001672, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1013880, 0⟩, ⟨1013880, 1016760, 128⟩, ⟨1016760, 1019464, 0⟩, ⟨1019464, 1021672, 128⟩, ⟨1021672, 1024744, 0⟩, ⟨1024744, 1026952, 128⟩, ⟨1026952, 1035112, 0⟩, ⟨1035112, 1037320, 128⟩, ⟨1037320, 1047088, 0⟩, ⟨1047088, 1051504, 128⟩, ⟨1051504, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L1-PLC-2-p3
  { src := 10, dst := 9, base := 0, entries := [⟨0, 70969, 127⟩, ⟨70969, 83305, 0⟩, ⟨83305, 86185, 128⟩, ⟨86185, 323177, 127⟩, ⟨323177, 335513, 0⟩, ⟨335513, 336185, 128⟩, ⟨336185, 573177, 127⟩, ⟨573177, 585513, 0⟩, ⟨585513, 586185, 128⟩, ⟨586185, 823177, 127⟩, ⟨823177, 835513, 0⟩, ⟨835513, 836185, 128⟩, ⟨836185, 1070969, 127⟩, ⟨1070969, 1083305, 0⟩, ⟨1083305, 1086185, 128⟩, ⟨1086185, 1323177, 127⟩, ⟨1323177, 1335513, 0⟩, ⟨1335513, 1336185, 128⟩, ⟨1336185, 1573177, 127⟩, ⟨1573177, 1585513, 0⟩, ⟨1585513, 1586185, 128⟩, ⟨1586185, 1823177, 127⟩, ⟨1823177, 1835513, 0⟩, ⟨1835513, 1836185, 128⟩, ⟨1836185, 2000000, 127⟩] },
  -- L1-PLC-3-p3
  { src := 15, dst := 14, base := 0, entries := [⟨0, 25035, 127⟩, ⟨25035, 37371, 0⟩, ⟨37371, 39579, 128⟩, ⟨39579, 46176, 0⟩, ⟨46176, 46848, 128⟩, ⟨46848, 283840, 127⟩, ⟨283840, 296176, 0⟩, ⟨296176, 296848, 128⟩, ⟨296848, 533840, 127⟩, ⟨533840, 546176, 0⟩, ⟨546176, 546848, 128⟩, ⟨546848, 783840, 127⟩, ⟨783840, 796176, 0⟩, ⟨796176, 796848, 128⟩, ⟨796848, 1025035, 127⟩, ⟨1025035, 1037371, 0⟩, ⟨1037371, 1039579, 128⟩, ⟨1039579, 1046176, 0⟩, ⟨1046176, 1046848, 128⟩, ⟨1046848, 1283840, 127⟩, ⟨1283840, 1296176, 0⟩, ⟨1296176, 1296848, 128⟩, ⟨1296848, 1533840, 127⟩, ⟨1533840, 1546176, 0⟩, ⟨1546176, 1546848, 128⟩, ⟨1546848, 1783840, 127⟩, ⟨1783840, 1796176, 0⟩, ⟨1796176, 1796848, 128⟩, ⟨1796848, 2000000, 127⟩] },
  -- L1-PLC-5-p3
  { src := 25, dst := 24, base := 0, entries := [⟨0, 40765, 127⟩, ⟨40765, 53101, 0⟩, ⟨53101, 55981, 128⟩, ⟨55981, 292973, 127⟩, ⟨292973, 305309, 0⟩, ⟨305309, 305981, 128⟩, ⟨305981, 542973, 127⟩, ⟨542973, 555309, 0⟩, ⟨555309, 555981, 128⟩, ⟨555981, 792973, 127⟩, ⟨792973, 805309, 0⟩, ⟨805309, 805981, 128⟩, ⟨805981, 1040765, 127⟩, ⟨1040765, 1053101, 0⟩, ⟨1053101, 1055981, 128⟩, ⟨1055981, 1292973, 127⟩, ⟨1292973, 1305309, 0⟩, ⟨1305309, 1305981, 128⟩, ⟨1305981, 1542973, 127⟩, ⟨1542973, 1555309, 0⟩, ⟨1555309, 1555981, 128⟩, ⟨1555981, 1792973, 127⟩, ⟨1792973, 1805309, 0⟩, ⟨1805309, 1805981, 128⟩, ⟨1805981, 2000000, 127⟩] },
  -- L1-RC-4-p0
  { src := 21, dst := 19, base := 0, entries := [⟨0, 7917, 0⟩, ⟨7917, 10125, 128⟩, ⟨10125, 995581, 127⟩, ⟨995581, 1007917, 0⟩, ⟨1007917, 1010125, 128⟩, ⟨1010125, 1995581, 127⟩, ⟨1995581, 2000000, 0⟩] },
  -- L1-RC-6-p0
  { src := 31, dst := 29, base := 0, entries := [⟨0, 5939, 127⟩, ⟨5939, 18275, 0⟩, ⟨18275, 20483, 128⟩, ⟨20483, 1005939, 127⟩, ⟨1005939, 1018275, 0⟩, ⟨1018275, 1020483, 128⟩, ⟨1020483, 2000000, 127⟩] },
  -- L1-SIO-2-p1
  { src := 13, dst := 9, base := 0, entries := [⟨0, 72546, 0⟩, ⟨72546, 79266, 128⟩, ⟨79266, 949186, 127⟩, ⟨949186, 1072546, 0⟩, ⟨1072546, 1079266, 128⟩, ⟨1079266, 1949186, 127⟩, ⟨1949186, 2000000, 0⟩] },
  -- L1-SIO-3-p1
  { src := 18, dst := 14, base := 0, entries := [⟨0, 3356, 0⟩, ⟨3356, 10076, 128⟩, ⟨10076, 879996, 127⟩, ⟨879996, 1003356, 0⟩, ⟨1003356, 1010076, 128⟩, ⟨1010076, 1879996, 127⟩, ⟨1879996, 2000000, 0⟩] },
  -- L1-SIO-5-p0
  { src := 28, dst := 24, base := 0, entries := [⟨0, 40110, 0⟩, ⟨40110, 46830, 128⟩, ⟨46830, 916750, 127⟩, ⟨916750, 1040110, 0⟩, ⟨1040110, 1046830, 128⟩, ⟨1046830, 1916750, 127⟩, ⟨1916750, 2000000, 0⟩] },
  -- L1-SPLC-p0
  { src := 2, dst := 0, base := 0, entries := [⟨0, 15232, 0⟩, ⟨15232, 48832, 128⟩, ⟨48832, 891872, 127⟩, ⟨891872, 1015232, 0⟩, ⟨1015232, 1048832, 128⟩, ⟨1048832, 1891872, 127⟩, ⟨1891872, 2000000, 0⟩] },
  -- L1-SW-0-p5
  { src := 0, dst := 323, base := 0, entries := [⟨0, 43289, 127⟩, ⟨43289, 44523, 0⟩, ⟨44523, 45339, 128⟩, ⟨45339, 53285, 127⟩, ⟨53285, 54519, 0⟩, ⟨54519, 54740, 128⟩, ⟨54740, 1002781, 127⟩, ⟨1002781, 1004015, 0⟩, ⟨1004015, 1004441, 128⟩, ⟨1004441, 1053285, 127⟩, ⟨1053285, 1054519, 0⟩, ⟨1054519, 1054740, 128⟩, ⟨1054740, 2000000, 127⟩] }
]
def ports4 : List AutoTSN.Port := [
  -- L1-SW-0-p6
  { src := 0, dst := 4, base := 0, entries := [⟨0, 37767, 127⟩, ⟨37767, 50103, 0⟩, ⟨50103, 54359, 128⟩, ⟨54359, 64486, 0⟩, ⟨64486, 76646, 128⟩, ⟨76646, 552150, 127⟩, ⟨552150, 564486, 0⟩, ⟨564486, 576646, 128⟩, ⟨576646, 1052150, 127⟩, ⟨1052150, 1064486, 0⟩, ⟨1064486, 1076646, 128⟩, ⟨1076646, 1552150, 127⟩, ⟨1552150, 1564486, 0⟩, ⟨1564486, 1576646, 128⟩, ⟨1576646, 2000000, 127⟩] },
  -- L1-SW-0-p4
  { src := 0, dst := 3, base := 0, entries := [⟨0, 25791, 127⟩, ⟨25791, 38127, 0⟩, ⟨38127, 46287, 128⟩, ⟨46287, 2000000, 127⟩] },
  -- L1-SW-0-p1
  { src := 0, dst := 1, base := 0, entries := [⟨0, 7642, 0⟩, ⟨7642, 9850, 128⟩, ⟨9850, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 29582, 0⟩, ⟨29582, 30254, 128⟩, ⟨30254, 34582, 0⟩, ⟨34582, 36790, 128⟩, ⟨36790, 39582, 0⟩, ⟨39582, 41790, 128⟩, ⟨41790, 44582, 0⟩, ⟨44582, 45766, 128⟩, ⟨45766, 49582, 0⟩, ⟨49582, 51790, 128⟩, ⟨51790, 58678, 0⟩, ⟨58678, 60886, 128⟩, ⟨60886, 63678, 0⟩, ⟨63678, 64862, 128⟩, ⟨64862, 71694, 0⟩, ⟨71694, 72878, 128⟩, ⟨72878, 79766, 0⟩, ⟨79766, 81974, 128⟩, ⟨81974, 89254, 0⟩, ⟨89254, 90438, 128⟩, ⟨90438, 94254, 0⟩, ⟨94254, 95438, 128⟩, ⟨95438, 99254, 0⟩, ⟨99254, 101462, 128⟩, ⟨101462, 104254, 0⟩, ⟨104254, 106462, 128⟩, ⟨106462, 109254, 0⟩, ⟨109254, 111462, 128⟩, ⟨111462, 114254, 0⟩, ⟨114254, 115438, 128⟩, ⟨115438, 552822, 127⟩, ⟨552822, 565158, 0⟩, ⟨565158, 565830, 128⟩, ⟨565830, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1029582, 0⟩, ⟨1029582, 1030254, 128⟩, ⟨1030254, 1034582, 0⟩, ⟨1034582, 1036790, 128⟩, ⟨1036790, 1039582, 0⟩, ⟨1039582, 1041790, 128⟩, ⟨1041790, 1044582, 0⟩, ⟨1044582, 1045766, 128⟩, ⟨1045766, 1049582, 0⟩, ⟨1049582, 1051790, 128⟩, ⟨1051790, 1058678, 0⟩, ⟨1058678, 1060886, 128⟩, ⟨1060886, 1063678, 0⟩, ⟨1063678, 1064862, 128⟩, ⟨1064862, 1071694, 0⟩, ⟨1071694, 1072878, 128⟩, ⟨1072878, 1079766, 0⟩, ⟨1079766, 1081974, 128⟩, ⟨1081974, 1089254, 0⟩, ⟨1089254, 1090438, 128⟩, ⟨1090438, 1094254, 0⟩, ⟨1094254, 1095438, 128⟩, ⟨1095438, 1099254, 0⟩, ⟨1099254, 1101462, 128⟩, ⟨1101462, 1552822, 127⟩, ⟨1552822, 1565158, 0⟩, ⟨1565158, 1565830, 128⟩, ⟨1565830, 1995306, 127⟩, ⟨1995306, 2000000, 0⟩] },
  -- L1-SW-0-p9
  { src := 0, dst := 2, base := 0, entries := [⟨0, 24582, 0⟩, ⟨24582, 31302, 128⟩, ⟨31302, 49070, 0⟩, ⟨49070, 55790, 128⟩, ⟨55790, 65158, 0⟩, ⟨65158, 71878, 128⟩, ⟨71878, 83230, 0⟩, ⟨83230, 96670, 128⟩, ⟨96670, 901222, 127⟩, ⟨901222, 1024582, 0⟩, ⟨1024582, 1031302, 128⟩, ⟨1031302, 1049070, 0⟩, ⟨1049070, 1055790, 128⟩, ⟨1055790, 1065158, 0⟩, ⟨1065158, 1071878, 128⟩, ⟨1071878, 1083230, 0⟩, ⟨1083230, 1096670, 128⟩, ⟨1096670, 1901222, 127⟩, ⟨1901222, 2000000, 0⟩] },
  -- L1-SW-0-p3
  { src := 0, dst := 5, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 19103, 0⟩, ⟨19103, 21311, 128⟩, ⟨21311, 24687, 0⟩, ⟨24687, 26895, 128⟩, ⟨26895, 31687, 0⟩, ⟨31687, 32359, 128⟩, ⟨32359, 38407, 0⟩, ⟨38407, 39079, 128⟩, ⟨39079, 45127, 0⟩, ⟨45127, 45799, 128⟩, ⟨45799, 52311, 0⟩, ⟨52311, 54519, 128⟩, ⟨54519, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1019103, 0⟩, ⟨1019103, 1021311, 128⟩, ⟨1021311, 1024687, 0⟩, ⟨1024687, 1026895, 128⟩, ⟨1026895, 1031687, 0⟩, ⟨1031687, 1032359, 128⟩, ⟨1032359, 1038407, 0⟩, ⟨1038407, 1039079, 128⟩, ⟨1039079, 1045127, 0⟩, ⟨1045127, 1045799, 128⟩, ⟨1045799, 1052311, 0⟩, ⟨1052311, 1054519, 128⟩, ⟨1054519, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L1-SW-0-p11
  { src := 0, dst := 38, base := 0, entries := [⟨0, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 19775, 0⟩, ⟨19775, 20447, 128⟩, ⟨20447, 24967, 0⟩, ⟨24967, 25639, 128⟩, ⟨25639, 29967, 0⟩, ⟨29967, 32175, 128⟩, ⟨32175, 40335, 0⟩, ⟨40335, 42543, 128⟩, ⟨42543, 51847, 0⟩, ⟨51847, 52519, 128⟩, ⟨52519, 998023, 127⟩, ⟨998023, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1019775, 0⟩, ⟨1019775, 1020447, 128⟩, ⟨1020447, 1024967, 0⟩, ⟨1024967, 1025639, 128⟩, ⟨1025639, 1029967, 0⟩, ⟨1029967, 1032175, 128⟩, ⟨1032175, 1040335, 0⟩, ⟨1040335, 1042543, 128⟩, ⟨1042543, 1051847, 0⟩, ⟨1051847, 1052519, 128⟩, ⟨1052519, 1998023, 127⟩, ⟨1998023, 2000000, 0⟩] },
  -- L1-SW-1-p1
  { src := 5, dst := 6, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 15229, 128⟩, ⟨15229, 885149, 127⟩, ⟨885149, 1008509, 0⟩, ⟨1008509, 1015229, 128⟩, ⟨1015229, 1885149, 127⟩, ⟨1885149, 2000000, 0⟩] },
  -- L1-SW-1-p3
  { src := 5, dst := 8, base := 0, entries := [⟨0, 13509, 0⟩, ⟨13509, 20229, 128⟩, ⟨20229, 890149, 127⟩, ⟨890149, 1013509, 0⟩, ⟨1013509, 1020229, 128⟩, ⟨1020229, 1890149, 127⟩, ⟨1890149, 2000000, 0⟩] }
]
def ports5 : List AutoTSN.Port := [
  -- L1-SW-1-p6
  { src := 5, dst := 0, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 20760, 0⟩, ⟨20760, 21432, 128⟩, ⟨21432, 29224, 0⟩, ⟨29224, 31432, 128⟩, ⟨31432, 40248, 0⟩, ⟨40248, 41432, 128⟩, ⟨41432, 45248, 0⟩, ⟨45248, 45920, 128⟩, ⟨45920, 53320, 0⟩, ⟨53320, 55528, 128⟩, ⟨55528, 59344, 0⟩, ⟨59344, 60528, 128⟩, ⟨60528, 73792, 127⟩, ⟨73792, 86128, 0⟩, ⟨86128, 86800, 128⟩, ⟨86800, 93896, 0⟩, ⟨93896, 96104, 128⟩, ⟨96104, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1020760, 0⟩, ⟨1020760, 1021432, 128⟩, ⟨1021432, 1029224, 0⟩, ⟨1029224, 1031432, 128⟩, ⟨1031432, 1040248, 0⟩, ⟨1040248, 1041432, 128⟩, ⟨1041432, 1045248, 0⟩, ⟨1045248, 1045920, 128⟩, ⟨1045920, 1053320, 0⟩, ⟨1053320, 1055528, 128⟩, ⟨1055528, 1059344, 0⟩, ⟨1059344, 1060528, 128⟩, ⟨1060528, 1073792, 127⟩, ⟨1073792, 1086128, 0⟩, ⟨1086128, 1086800, 128⟩, ⟨1086800, 1093896, 0⟩, ⟨1093896, 1096104, 128⟩, ⟨1096104, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L1-SW-1-p7
  { src := 5, dst := 9, base := 0, entries := [⟨0, 12125, 127⟩, ⟨12125, 24461, 0⟩, ⟨24461, 26669, 128⟩, ⟨26669, 30045, 0⟩, ⟨30045, 32253, 128⟩, ⟨32253, 35509, 0⟩, ⟨35509, 36181, 128⟩, ⟨36181, 42229, 0⟩, ⟨42229, 42901, 128⟩, ⟨42901, 48949, 0⟩, ⟨48949, 49621, 128⟩, ⟨49621, 57669, 0⟩, ⟨57669, 59877, 128⟩, ⟨59877, 1012125, 127⟩, ⟨1012125, 1024461, 0⟩, ⟨1024461, 1026669, 128⟩, ⟨1026669, 1030045, 0⟩, ⟨1030045, 1032253, 128⟩, ⟨1032253, 1035509, 0⟩, ⟨1035509, 1036181, 128⟩, ⟨1036181, 1042229, 0⟩, ⟨1042229, 1042901, 128⟩, ⟨1042901, 1048949, 0⟩, ⟨1048949, 1049621, 128⟩, ⟨1049621, 1057669, 0⟩, ⟨1057669, 1059877, 128⟩, ⟨1059877, 2000000, 127⟩] },
  -- L1-SW-2-p0
  { src := 9, dst := 11, base := 0, entries := [⟨0, 52771, 0⟩, ⟨52771, 59491, 128⟩, ⟨59491, 89210, 0⟩, ⟨89210, 95930, 128⟩, ⟨95930, 215850, 127⟩, ⟨215850, 339210, 0⟩, ⟨339210, 345930, 128⟩, ⟨345930, 465850, 127⟩, ⟨465850, 589210, 0⟩, ⟨589210, 595930, 128⟩, ⟨595930, 715850, 127⟩, ⟨715850, 839210, 0⟩, ⟨839210, 845930, 128⟩, ⟨845930, 929411, 127⟩, ⟨929411, 1052771, 0⟩, ⟨1052771, 1059491, 128⟩, ⟨1059491, 1089210, 0⟩, ⟨1089210, 1095930, 128⟩, ⟨1095930, 1215850, 127⟩, ⟨1215850, 1339210, 0⟩, ⟨1339210, 1345930, 128⟩, ⟨1345930, 1465850, 127⟩, ⟨1465850, 1589210, 0⟩, ⟨1589210, 1595930, 128⟩, ⟨1595930, 1715850, 127⟩, ⟨1715850, 1839210, 0⟩, ⟨1839210, 1845930, 128⟩, ⟨1845930, 1929411, 127⟩, ⟨1929411, 2000000, 0⟩] },
  -- L1-SW-2-p4
  { src := 9, dst := 10, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 23067, 127⟩, ⟨23067, 35403, 0⟩, ⟨35403, 37611, 128⟩, ⟨37611, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1023067, 127⟩, ⟨1023067, 1035403, 0⟩, ⟨1035403, 1037611, 128⟩, ⟨1037611, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L1-SW-2-p5
  { src := 9, dst := 5, base := 0, entries := [⟨0, 4602, 127⟩, ⟨4602, 16938, 0⟩, ⟨16938, 17610, 128⟩, ⟨17610, 23866, 0⟩, ⟨23866, 26074, 128⟩, ⟨26074, 35914, 0⟩, ⟨35914, 37098, 128⟩, ⟨37098, 41426, 0⟩, ⟨41426, 42098, 128⟩, ⟨42098, 47962, 0⟩, ⟨47962, 50170, 128⟩, ⟨50170, 69970, 127⟩, ⟨69970, 82306, 0⟩, ⟨82306, 82978, 128⟩, ⟨82978, 88538, 0⟩, ⟨88538, 90746, 128⟩, ⟨90746, 1004602, 127⟩, ⟨1004602, 1016938, 0⟩, ⟨1016938, 1017610, 128⟩, ⟨1017610, 1023866, 0⟩, ⟨1023866, 1026074, 128⟩, ⟨1026074, 1035914, 0⟩, ⟨1035914, 1037098, 128⟩, ⟨1037098, 1041426, 0⟩, ⟨1041426, 1042098, 128⟩, ⟨1042098, 1047962, 0⟩, ⟨1047962, 1050170, 128⟩, ⟨1050170, 1069970, 127⟩, ⟨1069970, 1082306, 0⟩, ⟨1082306, 1082978, 128⟩, ⟨1082978, 1088538, 0⟩, ⟨1088538, 1090746, 128⟩, ⟨1090746, 2000000, 127⟩] },
  -- L1-SW-2-p2
  { src := 9, dst := 14, base := 0, entries := [⟨0, 17483, 127⟩, ⟨17483, 29819, 0⟩, ⟨29819, 32027, 128⟩, ⟨32027, 39331, 0⟩, ⟨39331, 40003, 128⟩, ⟨40003, 46051, 0⟩, ⟨46051, 46723, 128⟩, ⟨46723, 50691, 127⟩, ⟨50691, 63027, 0⟩, ⟨63027, 65235, 128⟩, ⟨65235, 1017483, 127⟩, ⟨1017483, 1029819, 0⟩, ⟨1029819, 1032027, 128⟩, ⟨1032027, 1039331, 0⟩, ⟨1039331, 1040003, 128⟩, ⟨1040003, 1046051, 0⟩, ⟨1046051, 1046723, 128⟩, ⟨1046723, 1050691, 127⟩, ⟨1050691, 1063027, 0⟩, ⟨1063027, 1065235, 128⟩, ⟨1065235, 2000000, 127⟩] }
]
def ports6 : List AutoTSN.Port := [
  -- L1-SW-3-p0
  { src := 14, dst := 16, base := 0, entries := [⟨0, 43153, 0⟩, ⟨43153, 56593, 128⟩, ⟨56593, 176513, 127⟩, ⟨176513, 299873, 0⟩, ⟨299873, 306593, 128⟩, ⟨306593, 426513, 127⟩, ⟨426513, 549873, 0⟩, ⟨549873, 556593, 128⟩, ⟨556593, 676513, 127⟩, ⟨676513, 799873, 0⟩, ⟨799873, 806593, 128⟩, ⟨806593, 919793, 127⟩, ⟨919793, 1043153, 0⟩, ⟨1043153, 1056593, 128⟩, ⟨1056593, 1176513, 127⟩, ⟨1176513, 1299873, 0⟩, ⟨1299873, 1306593, 128⟩, ⟨1306593, 1426513, 127⟩, ⟨1426513, 1549873, 0⟩, ⟨1549873, 1556593, 128⟩, ⟨1556593, 1676513, 127⟩, ⟨1676513, 1799873, 0⟩, ⟨1799873, 1806593, 128⟩, ⟨1806593, 1919793, 127⟩, ⟨1919793, 2000000, 0⟩] },
  -- L1-SW-3-p4
  { src := 14, dst := 15, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 56049, 127⟩, ⟨56049, 68385, 0⟩, ⟨68385, 70593, 128⟩, ⟨70593, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1056049, 127⟩, ⟨1056049, 1068385, 0⟩, ⟨1068385, 1070593, 128⟩, ⟨1070593, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L1-SW-3-p6
  { src := 14, dst := 9, base := 0, entries := [⟨0, 780, 127⟩, ⟨780, 13116, 0⟩, ⟨13116, 13788, 128⟩, ⟨13788, 18508, 0⟩, ⟨18508, 20716, 128⟩, ⟨20716, 31580, 0⟩, ⟨31580, 32764, 128⟩, ⟨32764, 37604, 0⟩, ⟨37604, 38276, 128⟩, ⟨38276, 42604, 0⟩, ⟨42604, 44812, 128⟩, ⟨44812, 1000780, 127⟩, ⟨1000780, 1013116, 0⟩, ⟨1013116, 1013788, 128⟩, ⟨1013788, 1018508, 0⟩, ⟨1018508, 1020716, 128⟩, ⟨1020716, 1031580, 0⟩, ⟨1031580, 1032764, 128⟩, ⟨1032764, 1037604, 0⟩, ⟨1037604, 1038276, 128⟩, ⟨1038276, 1042604, 0⟩, ⟨1042604, 1044812, 128⟩, ⟨1044812, 2000000, 127⟩] },
  -- L1-SW-3-p2
  { src := 14, dst := 19, base := 0, entries := [⟨0, 22841, 127⟩, ⟨22841, 35177, 0⟩, ⟨35177, 37385, 128⟩, ⟨37385, 37537, 127⟩, ⟨37537, 49873, 0⟩, ⟨49873, 50545, 128⟩, ⟨50545, 1022841, 127⟩, ⟨1022841, 1035177, 0⟩, ⟨1035177, 1037385, 128⟩, ⟨1037385, 1037537, 127⟩, ⟨1037537, 1049873, 0⟩, ⟨1049873, 1050545, 128⟩, ⟨1050545, 2000000, 127⟩] },
  -- L1-SW-4-p4
  { src := 19, dst := 21, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 28199, 127⟩, ⟨28199, 40535, 0⟩, ⟨40535, 42743, 128⟩, ⟨42743, 53695, 0⟩, ⟨53695, 54367, 128⟩, ⟨54367, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1028199, 127⟩, ⟨1028199, 1040535, 0⟩, ⟨1040535, 1042743, 128⟩, ⟨1042743, 1053695, 0⟩, ⟨1053695, 1054367, 128⟩, ⟨1054367, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L1-SW-4-p6
  { src := 19, dst := 14, base := 0, entries := [⟨0, 814, 127⟩, ⟨814, 13150, 0⟩, ⟨13150, 15358, 128⟩, ⟨15358, 27246, 0⟩, ⟨27246, 28430, 128⟩, ⟨28430, 33782, 0⟩, ⟨33782, 34454, 128⟩, ⟨34454, 1000814, 127⟩, ⟨1000814, 1013150, 0⟩, ⟨1013150, 1015358, 128⟩, ⟨1015358, 1027246, 0⟩, ⟨1027246, 1028430, 128⟩, ⟨1028430, 1033782, 0⟩, ⟨1033782, 1034454, 128⟩, ⟨1034454, 2000000, 127⟩] },
  -- L1-SW-5-p2
  { src := 24, dst := 26, base := 0, entries := [⟨0, 40255, 0⟩, ⟨40255, 46975, 128⟩, ⟨46975, 59006, 0⟩, ⟨59006, 65726, 128⟩, ⟨65726, 185646, 127⟩, ⟨185646, 309006, 0⟩, ⟨309006, 315726, 128⟩, ⟨315726, 435646, 127⟩, ⟨435646, 559006, 0⟩, ⟨559006, 565726, 128⟩, ⟨565726, 685646, 127⟩, ⟨685646, 809006, 0⟩, ⟨809006, 815726, 128⟩, ⟨815726, 916895, 127⟩, ⟨916895, 1040255, 0⟩, ⟨1040255, 1046975, 128⟩, ⟨1046975, 1059006, 0⟩, ⟨1059006, 1065726, 128⟩, ⟨1065726, 1185646, 127⟩, ⟨1185646, 1309006, 0⟩, ⟨1309006, 1315726, 128⟩, ⟨1315726, 1435646, 127⟩, ⟨1435646, 1559006, 0⟩, ⟨1559006, 1565726, 128⟩, ⟨1565726, 1685646, 127⟩, ⟨1685646, 1809006, 0⟩, ⟨1809006, 1815726, 128⟩, ⟨1815726, 1916895, 127⟩, ⟨1916895, 2000000, 0⟩] },
  -- L1-SW-5-p6
  { src := 24, dst := 25, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 39063, 127⟩, ⟨39063, 51399, 0⟩, ⟨51399, 53607, 128⟩, ⟨53607, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1039063, 127⟩, ⟨1039063, 1051399, 0⟩, ⟨1051399, 1053607, 128⟩, ⟨1053607, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] }
]
def ports7 : List AutoTSN.Port := [
  -- L1-SW-5-p4
  { src := 24, dst := 29, base := 0, entries := [⟨0, 37534, 127⟩, ⟨37534, 49870, 0⟩, ⟨49870, 50542, 128⟩, ⟨50542, 58334, 0⟩, ⟨58334, 60542, 128⟩, ⟨60542, 1037534, 127⟩, ⟨1037534, 1049870, 0⟩, ⟨1049870, 1050542, 128⟩, ⟨1050542, 1058334, 0⟩, ⟨1058334, 1060542, 128⟩, ⟨1060542, 2000000, 127⟩] },
  -- L1-SW-6-p6
  { src := 29, dst := 31, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 44073, 127⟩, ⟨44073, 56409, 0⟩, ⟨56409, 58617, 128⟩, ⟨58617, 63313, 0⟩, ⟨63313, 63985, 128⟩, ⟨63985, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1044073, 127⟩, ⟨1044073, 1056409, 0⟩, ⟨1056409, 1058617, 128⟩, ⟨1058617, 1063313, 0⟩, ⟨1063313, 1063985, 128⟩, ⟨1063985, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L1-SW-6-p0
  { src := 29, dst := 24, base := 0, entries := [⟨0, 24097, 127⟩, ⟨24097, 36433, 0⟩, ⟨36433, 37105, 128⟩, ⟨37105, 46041, 0⟩, ⟨46041, 48249, 128⟩, ⟨48249, 1024097, 127⟩, ⟨1024097, 1036433, 0⟩, ⟨1036433, 1037105, 128⟩, ⟨1037105, 1046041, 0⟩, ⟨1046041, 1048249, 128⟩, ⟨1048249, 2000000, 127⟩] },
  -- L1-SW-6-p4
  { src := 29, dst := 34, base := 0, entries := [⟨0, 11172, 127⟩, ⟨11172, 23508, 0⟩, ⟨23508, 25716, 128⟩, ⟨25716, 41356, 127⟩, ⟨41356, 53692, 0⟩, ⟨53692, 54364, 128⟩, ⟨54364, 58692, 0⟩, ⟨58692, 59876, 128⟩, ⟨59876, 63692, 0⟩, ⟨63692, 65900, 128⟩, ⟨65900, 71764, 0⟩, ⟨71764, 72436, 128⟩, ⟨72436, 1011172, 127⟩, ⟨1011172, 1023508, 0⟩, ⟨1023508, 1025716, 128⟩, ⟨1025716, 1041356, 127⟩, ⟨1041356, 1053692, 0⟩, ⟨1053692, 1054364, 128⟩, ⟨1054364, 1058692, 0⟩, ⟨1058692, 1059876, 128⟩, ⟨1059876, 1063692, 0⟩, ⟨1063692, 1065900, 128⟩, ⟨1065900, 1071764, 0⟩, ⟨1071764, 1072436, 128⟩, ⟨1072436, 2000000, 127⟩] },
  -- L1-SW-7-p0
  { src := 34, dst := 29, base := 0, entries := [⟨0, 20275, 127⟩, ⟨20275, 32611, 0⟩, ⟨32611, 33283, 128⟩, ⟨33283, 40683, 0⟩, ⟨40683, 42891, 128⟩, ⟨42891, 51051, 0⟩, ⟨51051, 53259, 128⟩, ⟨53259, 59491, 0⟩, ⟨59491, 60163, 128⟩, ⟨60163, 1020275, 127⟩, ⟨1020275, 1032611, 0⟩, ⟨1032611, 1033283, 128⟩, ⟨1033283, 1040683, 0⟩, ⟨1040683, 1042891, 128⟩, ⟨1042891, 1051051, 0⟩, ⟨1051051, 1053259, 128⟩, ⟨1053259, 1059491, 0⟩, ⟨1059491, 1060163, 128⟩, ⟨1060163, 2000000, 127⟩] },
  -- L1-SW-7-p4
  { src := 34, dst := 38, base := 0, entries := [⟨0, 16530, 127⟩, ⟨16530, 28866, 0⟩, ⟨28866, 31074, 128⟩, ⟨31074, 33866, 0⟩, ⟨33866, 46026, 128⟩, ⟨46026, 57514, 0⟩, ⟨57514, 58186, 128⟩, ⟨58186, 63026, 0⟩, ⟨63026, 64210, 128⟩, ⟨64210, 69050, 0⟩, ⟨69050, 71258, 128⟩, ⟨71258, 75586, 0⟩, ⟨75586, 76258, 128⟩, ⟨76258, 80586, 0⟩, ⟨80586, 81770, 128⟩, ⟨81770, 93538, 0⟩, ⟨93538, 95746, 128⟩, ⟨95746, 521530, 127⟩, ⟨521530, 533866, 0⟩, ⟨533866, 546026, 128⟩, ⟨546026, 1016530, 127⟩, ⟨1016530, 1028866, 0⟩, ⟨1028866, 1031074, 128⟩, ⟨1031074, 1033866, 0⟩, ⟨1033866, 1046026, 128⟩, ⟨1046026, 1057514, 0⟩, ⟨1057514, 1058186, 128⟩, ⟨1058186, 1063026, 0⟩, ⟨1063026, 1064210, 128⟩, ⟨1064210, 1069050, 0⟩, ⟨1069050, 1071258, 128⟩, ⟨1071258, 1075586, 0⟩, ⟨1075586, 1076258, 128⟩, ⟨1076258, 1080586, 0⟩, ⟨1080586, 1081770, 128⟩, ⟨1081770, 1521530, 127⟩, ⟨1521530, 1533866, 0⟩, ⟨1533866, 1546026, 128⟩, ⟨1546026, 2000000, 127⟩] },
  -- L1-SW-8-p1
  { src := 38, dst := 39, base := 0, entries := [⟨0, 23597, 0⟩, ⟨23597, 30317, 128⟩, ⟨30317, 900237, 127⟩, ⟨900237, 1023597, 0⟩, ⟨1023597, 1030317, 128⟩, ⟨1030317, 1900237, 127⟩, ⟨1900237, 2000000, 0⟩] },
  -- L1-SW-8-p3
  { src := 38, dst := 41, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L1-SW-8-p4
  { src := 38, dst := 0, base := 0, entries := [⟨0, 13424, 127⟩, ⟨13424, 25760, 0⟩, ⟨25760, 26432, 128⟩, ⟨26432, 34224, 0⟩, ⟨34224, 36432, 128⟩, ⟨36432, 36840, 127⟩, ⟨36840, 49176, 0⟩, ⟨49176, 62008, 128⟩, ⟨62008, 67360, 0⟩, ⟨67360, 68544, 128⟩, ⟨68544, 74408, 0⟩, ⟨74408, 76616, 128⟩, ⟨76616, 79408, 0⟩, ⟨79408, 80080, 128⟩, ⟨80080, 84920, 0⟩, ⟨84920, 86104, 128⟩, ⟨86104, 89920, 0⟩, ⟨89920, 91104, 128⟩, ⟨91104, 98896, 0⟩, ⟨98896, 101104, 128⟩, ⟨101104, 536840, 127⟩, ⟨536840, 549176, 0⟩, ⟨549176, 562008, 128⟩, ⟨562008, 1013424, 127⟩, ⟨1013424, 1025760, 0⟩, ⟨1025760, 1026432, 128⟩, ⟨1026432, 1034224, 0⟩, ⟨1034224, 1036432, 128⟩, ⟨1036432, 1036840, 127⟩, ⟨1036840, 1049176, 0⟩, ⟨1049176, 1062008, 128⟩, ⟨1062008, 1067360, 0⟩, ⟨1067360, 1068544, 128⟩, ⟨1068544, 1074408, 0⟩, ⟨1074408, 1076616, 128⟩, ⟨1076616, 1079408, 0⟩, ⟨1079408, 1080080, 128⟩, ⟨1080080, 1084920, 0⟩, ⟨1084920, 1086104, 128⟩, ⟨1086104, 1089920, 0⟩, ⟨1089920, 1091104, 128⟩, ⟨1091104, 1536840, 127⟩, ⟨1536840, 1549176, 0⟩, ⟨1549176, 1562008, 128⟩, ⟨1562008, 2000000, 127⟩] }
]
def ports8 : List AutoTSN.Port := [
  -- L1-SW-8-p0
  { src := 38, dst := 34, base := 0, entries := [⟨0, 16453, 127⟩, ⟨16453, 28789, 0⟩, ⟨28789, 29461, 128⟩, ⟨29461, 35325, 0⟩, ⟨35325, 37533, 128⟩, ⟨37533, 45693, 0⟩, ⟨45693, 47901, 128⟩, ⟨47901, 55669, 0⟩, ⟨55669, 56341, 128⟩, ⟨56341, 1016453, 127⟩, ⟨1016453, 1028789, 0⟩, ⟨1028789, 1029461, 128⟩, ⟨1029461, 1035325, 0⟩, ⟨1035325, 1037533, 128⟩, ⟨1037533, 1045693, 0⟩, ⟨1045693, 1047901, 128⟩, ⟨1047901, 1055669, 0⟩, ⟨1055669, 1056341, 128⟩, ⟨1056341, 2000000, 127⟩] },
  -- L1-TST-7-p0
  { src := 36, dst := 34, base := 0, entries := [⟨0, 75969, 127⟩, ⟨75969, 88305, 0⟩, ⟨88305, 90513, 128⟩, ⟨90513, 2000000, 127⟩] },
  -- L2-CAM-4-p1
  { src := 62, dst := 61, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L2-CAM-7-p0
  { src := 77, dst := 76, base := 0, entries := [⟨0, 16345, 127⟩, ⟨16345, 28681, 0⟩, ⟨28681, 40841, 128⟩, ⟨40841, 516345, 127⟩, ⟨516345, 528681, 0⟩, ⟨528681, 540841, 128⟩, ⟨540841, 1016345, 127⟩, ⟨1016345, 1028681, 0⟩, ⟨1028681, 1040841, 128⟩, ⟨1040841, 1516345, 127⟩, ⟨1516345, 1528681, 0⟩, ⟨1528681, 1540841, 128⟩, ⟨1540841, 2000000, 127⟩] },
  -- L2-DRV-1A-p1
  { src := 48, dst := 47, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L2-DRV-1B-p1
  { src := 50, dst := 47, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L2-DRV-8A-p0
  { src := 81, dst := 80, base := 0, entries := [⟨0, 438216, 127⟩, ⟨438216, 561576, 0⟩, ⟨561576, 568296, 128⟩, ⟨568296, 1438216, 127⟩, ⟨1438216, 1561576, 0⟩, ⟨1561576, 1568296, 128⟩, ⟨1568296, 2000000, 127⟩] },
  -- L2-DRV-8B-p0
  { src := 83, dst := 80, base := 0, entries := [⟨0, 16000, 0⟩, ⟨16000, 22720, 128⟩, ⟨22720, 892640, 127⟩, ⟨892640, 1016000, 0⟩, ⟨1016000, 1022720, 128⟩, ⟨1022720, 1892640, 127⟩, ⟨1892640, 2000000, 0⟩] },
  -- L2-EDGE-p0
  { src := 46, dst := 42, base := 0, entries := [⟨0, 105486, 127⟩, ⟨105486, 117822, 0⟩, ⟨117822, 128190, 128⟩, ⟨128190, 2000000, 127⟩] },
  -- L2-HMI-p1
  { src := 45, dst := 42, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L2-IO-1-p1
  { src := 49, dst := 47, base := 0, entries := [⟨0, 72480, 0⟩, ⟨72480, 84320, 128⟩, ⟨84320, 949120, 127⟩, ⟨949120, 1072480, 0⟩, ⟨1072480, 1084320, 128⟩, ⟨1084320, 1949120, 127⟩, ⟨1949120, 2000000, 0⟩] },
  -- L2-IO-2-p0
  { src := 54, dst := 51, base := 0, entries := [⟨0, 57122, 0⟩, ⟨57122, 68962, 128⟩, ⟨68962, 933762, 127⟩, ⟨933762, 1057122, 0⟩, ⟨1057122, 1068962, 128⟩, ⟨1068962, 1933762, 127⟩, ⟨1933762, 2000000, 0⟩] },
  -- L2-IO-3-p0
  { src := 59, dst := 56, base := 0, entries := [⟨0, 42724, 0⟩, ⟨42724, 54564, 128⟩, ⟨54564, 919364, 127⟩, ⟨919364, 1042724, 0⟩, ⟨1042724, 1054564, 128⟩, ⟨1054564, 1919364, 127⟩, ⟨1919364, 2000000, 0⟩] },
  -- L2-IO-4-p0
  { src := 64, dst := 61, base := 0, entries := [⟨0, 27366, 0⟩, ⟨27366, 39206, 128⟩, ⟨39206, 904006, 127⟩, ⟨904006, 1027366, 0⟩, ⟨1027366, 1039206, 128⟩, ⟨1039206, 1904006, 127⟩, ⟨1904006, 2000000, 0⟩] },
  -- L2-IO-5-p0
  { src := 69, dst := 66, base := 0, entries := [⟨0, 43454, 0⟩, ⟨43454, 55294, 128⟩, ⟨55294, 920094, 127⟩, ⟨920094, 1043454, 0⟩, ⟨1043454, 1055294, 128⟩, ⟨1055294, 1920094, 127⟩, ⟨1920094, 2000000, 0⟩] },
  -- L2-IO-6-p0
  { src := 74, dst := 71, base := 0, entries := [⟨0, 58812, 0⟩, ⟨58812, 70652, 128⟩, ⟨70652, 935452, 127⟩, ⟨935452, 1058812, 0⟩, ⟨1058812, 1070652, 128⟩, ⟨1070652, 1935452, 127⟩, ⟨1935452, 2000000, 0⟩] },
  -- L2-IO-7-p0
  { src := 79, dst := 76, base := 0, entries := [⟨0, 73658, 0⟩, ⟨73658, 85498, 128⟩, ⟨85498, 950298, 127⟩, ⟨950298, 1073658, 0⟩, ⟨1073658, 1085498, 128⟩, ⟨1085498, 1950298, 127⟩, ⟨1950298, 2000000, 0⟩] },
  -- L2-IO-8-p0
  { src := 82, dst := 80, base := 0, entries := [⟨0, 82992, 0⟩, ⟨82992, 94832, 128⟩, ⟨94832, 959632, 127⟩, ⟨959632, 1082992, 0⟩, ⟨1082992, 1094832, 128⟩, ⟨1094832, 1959632, 127⟩, ⟨1959632, 2000000, 0⟩] },
  -- L2-LC-4-p1
  { src := 65, dst := 61, base := 0, entries := [⟨0, 39022, 0⟩, ⟨39022, 45742, 128⟩, ⟨45742, 915662, 127⟩, ⟨915662, 1039022, 0⟩, ⟨1039022, 1045742, 128⟩, ⟨1045742, 1915662, 127⟩, ⟨1915662, 2000000, 0⟩] },
  -- L2-PLC-p1
  { src := 43, dst := 42, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 9464, 0⟩, ⟨9464, 13880, 128⟩, ⟨13880, 14464, 0⟩, ⟨14464, 23136, 128⟩, ⟨23136, 34296, 0⟩, ⟨34296, 38712, 128⟩, ⟨38712, 984408, 127⟩, ⟨984408, 996744, 0⟩, ⟨996744, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1009464, 0⟩, ⟨1009464, 1013880, 128⟩, ⟨1013880, 1014464, 0⟩, ⟨1014464, 1027040, 128⟩, ⟨1027040, 1034296, 0⟩, ⟨1034296, 1038712, 128⟩, ⟨1038712, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L2-RC-2-p1
  { src := 52, dst := 51, base := 0, entries := [⟨0, 26297, 127⟩, ⟨26297, 38633, 0⟩, ⟨38633, 42025, 128⟩, ⟨42025, 1026297, 127⟩, ⟨1026297, 1038633, 0⟩, ⟨1038633, 1042025, 128⟩, ⟨1042025, 2000000, 127⟩] },
  -- L2-RC-3-p1
  { src := 57, dst := 56, base := 0, entries := [⟨0, 10939, 127⟩, ⟨10939, 23275, 0⟩, ⟨23275, 26667, 128⟩, ⟨26667, 1010939, 127⟩, ⟨1010939, 1023275, 0⟩, ⟨1023275, 1026667, 128⟩, ⟨1026667, 2000000, 127⟩] }
]
def ports9 : List AutoTSN.Port := [
  -- L2-RC-4-p0
  { src := 63, dst := 61, base := 0, entries := [⟨0, 7917, 0⟩, ⟨7917, 10125, 128⟩, ⟨10125, 995581, 127⟩, ⟨995581, 1007917, 0⟩, ⟨1007917, 1010125, 128⟩, ⟨1010125, 1995581, 127⟩, ⟨1995581, 2000000, 0⟩] },
  -- L2-RC-5-p0
  { src := 67, dst := 66, base := 0, entries := [⟨0, 581, 127⟩, ⟨581, 12917, 0⟩, ⟨12917, 16309, 128⟩, ⟨16309, 1000581, 127⟩, ⟨1000581, 1012917, 0⟩, ⟨1012917, 1016309, 128⟩, ⟨1016309, 2000000, 127⟩] },
  -- L2-RC-6-p0
  { src := 72, dst := 71, base := 0, entries := [⟨0, 15939, 127⟩, ⟨15939, 28275, 0⟩, ⟨28275, 31667, 128⟩, ⟨31667, 1015939, 127⟩, ⟨1015939, 1028275, 0⟩, ⟨1028275, 1031667, 128⟩, ⟨1031667, 2000000, 127⟩] },
  -- L2-SIO-2-p1
  { src := 55, dst := 51, base := 0, entries := [⟨0, 80498, 0⟩, ⟨80498, 87218, 128⟩, ⟨87218, 957138, 127⟩, ⟨957138, 1080498, 0⟩, ⟨1080498, 1087218, 128⟩, ⟨1087218, 1957138, 127⟩, ⟨1957138, 2000000, 0⟩] },
  -- L2-SIO-3-p1
  { src := 60, dst := 56, base := 0, entries := [⟨0, 3356, 0⟩, ⟨3356, 10076, 128⟩, ⟨10076, 879996, 127⟩, ⟨879996, 1003356, 0⟩, ⟨1003356, 1010076, 128⟩, ⟨1010076, 1879996, 127⟩, ⟨1879996, 2000000, 0⟩] },
  -- L2-SIO-5-p0
  { src := 70, dst := 66, base := 0, entries := [⟨0, 55110, 0⟩, ⟨55110, 61830, 128⟩, ⟨61830, 931750, 127⟩, ⟨931750, 1055110, 0⟩, ⟨1055110, 1061830, 128⟩, ⟨1061830, 1931750, 127⟩, ⟨1931750, 2000000, 0⟩] },
  -- L2-SIO-6-p0
  { src := 75, dst := 71, base := 0, entries := [⟨0, 69956, 0⟩, ⟨69956, 76676, 128⟩, ⟨76676, 946596, 127⟩, ⟨946596, 1069956, 0⟩, ⟨1069956, 1076676, 128⟩, ⟨1076676, 1946596, 127⟩, ⟨1946596, 2000000, 0⟩] },
  -- L2-SPLC-p0
  { src := 44, dst := 42, base := 0, entries := [⟨0, 21488, 0⟩, ⟨21488, 28208, 128⟩, ⟨28208, 898128, 127⟩, ⟨898128, 1021488, 0⟩, ⟨1021488, 1028208, 128⟩, ⟨1028208, 1898128, 127⟩, ⟨1898128, 2000000, 0⟩] },
  -- L2-SW-0-p7
  { src := 42, dst := 324, base := 0, entries := [⟨0, 24917, 127⟩, ⟨24917, 26151, 0⟩, ⟨26151, 26577, 128⟩, ⟨26577, 38285, 127⟩, ⟨38285, 39519, 0⟩, ⟨39519, 39740, 128⟩, ⟨39740, 129971, 127⟩, ⟨129971, 131205, 0⟩, ⟨131205, 132021, 128⟩, ⟨132021, 1038285, 127⟩, ⟨1038285, 1039519, 0⟩, ⟨1039519, 1039740, 128⟩, ⟨1039740, 2000000, 127⟩] },
  -- L2-SW-0-p6
  { src := 42, dst := 46, base := 0, entries := [⟨0, 62150, 127⟩, ⟨62150, 74486, 0⟩, ⟨74486, 86646, 128⟩, ⟨86646, 97734, 127⟩, ⟨97734, 110070, 0⟩, ⟨110070, 114326, 128⟩, ⟨114326, 117326, 0⟩, ⟨117326, 121582, 128⟩, ⟨121582, 122326, 0⟩, ⟨122326, 126582, 128⟩, ⟨126582, 562150, 127⟩, ⟨562150, 574486, 0⟩, ⟨574486, 590902, 128⟩, ⟨590902, 991679, 127⟩, ⟨991679, 1004015, 0⟩, ⟨1004015, 1008271, 128⟩, ⟨1008271, 1062150, 127⟩, ⟨1062150, 1074486, 0⟩, ⟨1074486, 1086646, 128⟩, ⟨1086646, 1562150, 127⟩, ⟨1562150, 1574486, 0⟩, ⟨1574486, 1586646, 128⟩, ⟨1586646, 2000000, 127⟩] },
  -- L2-SW-0-p4
  { src := 42, dst := 45, base := 0, entries := [⟨0, 1017719, 127⟩, ⟨1017719, 1030055, 0⟩, ⟨1030055, 1038215, 128⟩, ⟨1038215, 2000000, 127⟩] },
  -- L2-SW-0-p0
  { src := 42, dst := 43, base := 0, entries := [⟨0, 5234, 0⟩, ⟨5234, 6418, 128⟩, ⟨6418, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 29582, 0⟩, ⟨29582, 30254, 128⟩, ⟨30254, 34582, 0⟩, ⟨34582, 36790, 128⟩, ⟨36790, 39582, 0⟩, ⟨39582, 41790, 128⟩, ⟨41790, 44582, 0⟩, ⟨44582, 46790, 128⟩, ⟨46790, 49582, 0⟩, ⟨49582, 51790, 128⟩, ⟨51790, 54582, 0⟩, ⟨54582, 56790, 128⟩, ⟨56790, 59582, 0⟩, ⟨59582, 60766, 128⟩, ⟨60766, 64582, 0⟩, ⟨64582, 66790, 128⟩, ⟨66790, 70606, 0⟩, ⟨70606, 71790, 128⟩, ⟨71790, 75670, 0⟩, ⟨75670, 76854, 128⟩, ⟨76854, 80670, 0⟩, ⟨80670, 81854, 128⟩, ⟨81854, 86694, 0⟩, ⟨86694, 87878, 128⟩, ⟨87878, 91694, 0⟩, ⟨91694, 92878, 128⟩, ⟨92878, 97206, 0⟩, ⟨97206, 98390, 128⟩, ⟨98390, 102206, 0⟩, ⟨102206, 103390, 128⟩, ⟨103390, 108230, 0⟩, ⟨108230, 110438, 128⟩, ⟨110438, 118045, 0⟩, ⟨118045, 120253, 128⟩, ⟨120253, 123045, 0⟩, ⟨123045, 125253, 128⟩, ⟨125253, 562822, 127⟩, ⟨562822, 575158, 0⟩, ⟨575158, 575830, 128⟩, ⟨575830, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1029582, 0⟩, ⟨1029582, 1030254, 128⟩, ⟨1030254, 1034582, 0⟩, ⟨1034582, 1036790, 128⟩, ⟨1036790, 1039582, 0⟩, ⟨1039582, 1041790, 128⟩, ⟨1041790, 1044582, 0⟩, ⟨1044582, 1046790, 128⟩, ⟨1046790, 1049582, 0⟩, ⟨1049582, 1051790, 128⟩, ⟨1051790, 1054582, 0⟩, ⟨1054582, 1056790, 128⟩, ⟨1056790, 1059582, 0⟩, ⟨1059582, 1060766, 128⟩, ⟨1060766, 1064582, 0⟩, ⟨1064582, 1066790, 128⟩, ⟨1066790, 1070606, 0⟩, ⟨1070606, 1071790, 128⟩, ⟨1071790, 1075670, 0⟩, ⟨1075670, 1076854, 128⟩, ⟨1076854, 1080670, 0⟩, ⟨1080670, 1081854, 128⟩, ⟨1081854, 1086694, 0⟩, ⟨1086694, 1087878, 128⟩, ⟨1087878, 1091694, 0⟩, ⟨1091694, 1092878, 128⟩, ⟨1092878, 1097206, 0⟩, ⟨1097206, 1098390, 128⟩, ⟨1098390, 1102206, 0⟩, ⟨1102206, 1103390, 128⟩, ⟨1103390, 1562822, 127⟩, ⟨1562822, 1575158, 0⟩, ⟨1575158, 1575830, 128⟩, ⟨1575830, 1992898, 127⟩, ⟨1992898, 2000000, 0⟩] }
]
def ports10 : List AutoTSN.Port := [
  -- L2-SW-0-p11
  { src := 42, dst := 44, base := 0, entries := [⟨0, 24582, 0⟩, ⟨24582, 31302, 128⟩, ⟨31302, 64070, 0⟩, ⟨64070, 70790, 128⟩, ⟨70790, 80158, 0⟩, ⟨80158, 86878, 128⟩, ⟨86878, 91182, 0⟩, ⟨91182, 104622, 128⟩, ⟨104622, 901222, 127⟩, ⟨901222, 1024582, 0⟩, ⟨1024582, 1031302, 128⟩, ⟨1031302, 1064070, 0⟩, ⟨1064070, 1070790, 128⟩, ⟨1070790, 1080158, 0⟩, ⟨1080158, 1086878, 128⟩, ⟨1086878, 1091182, 0⟩, ⟨1091182, 1104622, 128⟩, ⟨1104622, 1901222, 127⟩, ⟨1901222, 2000000, 0⟩] },
  -- L2-SW-0-p1
  { src := 42, dst := 47, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 14687, 0⟩, ⟨14687, 16895, 128⟩, ⟨16895, 19687, 0⟩, ⟨19687, 21895, 128⟩, ⟨21895, 31223, 0⟩, ⟨31223, 31895, 128⟩, ⟨31895, 41727, 0⟩, ⟨41727, 43935, 128⟩, ⟨43935, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1014687, 0⟩, ⟨1014687, 1016895, 128⟩, ⟨1016895, 1019687, 0⟩, ⟨1019687, 1021895, 128⟩, ⟨1021895, 1031223, 0⟩, ⟨1031223, 1031895, 128⟩, ⟨1031895, 1041727, 0⟩, ⟨1041727, 1043935, 128⟩, ⟨1043935, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L2-SW-0-p9
  { src := 42, dst := 80, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 16895, 0⟩, ⟨16895, 19103, 128⟩, ⟨19103, 21895, 0⟩, ⟨21895, 24103, 128⟩, ⟨24103, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1016895, 0⟩, ⟨1016895, 1019103, 128⟩, ⟨1019103, 1021895, 0⟩, ⟨1021895, 1024103, 128⟩, ⟨1024103, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] },
  -- L2-SW-1-p3
  { src := 47, dst := 48, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 15229, 128⟩, ⟨15229, 885149, 127⟩, ⟨885149, 1008509, 0⟩, ⟨1008509, 1015229, 128⟩, ⟨1015229, 1885149, 127⟩, ⟨1885149, 2000000, 0⟩] },
  -- L2-SW-1-p1
  { src := 47, dst := 50, base := 0, entries := [⟨0, 13509, 0⟩, ⟨13509, 20229, 128⟩, ⟨20229, 890149, 127⟩, ⟨890149, 1013509, 0⟩, ⟨1013509, 1020229, 128⟩, ⟨1020229, 1890149, 127⟩, ⟨1890149, 2000000, 0⟩] },
  -- L2-SW-1-p2
  { src := 47, dst := 42, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 20760, 0⟩, ⟨20760, 21432, 128⟩, ⟨21432, 29224, 0⟩, ⟨29224, 31432, 128⟩, ⟨31432, 39224, 0⟩, ⟨39224, 41432, 128⟩, ⟨41432, 49224, 0⟩, ⟨49224, 51432, 128⟩, ⟨51432, 55248, 0⟩, ⟨55248, 56432, 128⟩, ⟨56432, 60248, 0⟩, ⟨60248, 60920, 128⟩, ⟨60920, 66272, 0⟩, ⟨66272, 67456, 128⟩, ⟨67456, 76336, 0⟩, ⟨76336, 77520, 128⟩, ⟨77520, 87360, 0⟩, ⟨87360, 88544, 128⟩, ⟨88544, 94080, 0⟩, ⟨94080, 94752, 128⟩, ⟨94752, 102664, 0⟩, ⟨102664, 106920, 128⟩, ⟨106920, 566904, 127⟩, ⟨566904, 579240, 0⟩, ⟨579240, 583496, 128⟩, ⟨583496, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1020760, 0⟩, ⟨1020760, 1021432, 128⟩, ⟨1021432, 1029224, 0⟩, ⟨1029224, 1031432, 128⟩, ⟨1031432, 1039224, 0⟩, ⟨1039224, 1041432, 128⟩, ⟨1041432, 1049224, 0⟩, ⟨1049224, 1051432, 128⟩, ⟨1051432, 1055248, 0⟩, ⟨1055248, 1056432, 128⟩, ⟨1056432, 1060248, 0⟩, ⟨1060248, 1060920, 128⟩, ⟨1060920, 1066272, 0⟩, ⟨1066272, 1067456, 128⟩, ⟨1067456, 1076336, 0⟩, ⟨1076336, 1077520, 128⟩, ⟨1077520, 1087360, 0⟩, ⟨1087360, 1088544, 128⟩, ⟨1088544, 1094080, 0⟩, ⟨1094080, 1094752, 128⟩, ⟨1094752, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L2-SW-1-p5
  { src := 47, dst := 51, base := 0, entries := [⟨0, 7709, 127⟩, ⟨7709, 20045, 0⟩, ⟨20045, 22253, 128⟩, ⟨22253, 25045, 0⟩, ⟨25045, 27253, 128⟩, ⟨27253, 35045, 0⟩, ⟨35045, 35717, 128⟩, ⟨35717, 47085, 0⟩, ⟨47085, 49293, 128⟩, ⟨49293, 1007709, 127⟩, ⟨1007709, 1020045, 0⟩, ⟨1020045, 1022253, 128⟩, ⟨1022253, 1025045, 0⟩, ⟨1025045, 1027253, 128⟩, ⟨1027253, 1035045, 0⟩, ⟨1035045, 1035717, 128⟩, ⟨1035717, 1047085, 0⟩, ⟨1047085, 1049293, 128⟩, ⟨1049293, 2000000, 127⟩] },
  -- L2-SW-2-p3
  { src := 51, dst := 52, base := 0, entries := [⟨0, 40107, 127⟩, ⟨40107, 52443, 0⟩, ⟨52443, 54651, 128⟩, ⟨54651, 1040107, 127⟩, ⟨1040107, 1052443, 0⟩, ⟨1052443, 1054651, 128⟩, ⟨1054651, 2000000, 127⟩] }
]
def ports11 : List AutoTSN.Port := [
  -- L2-SW-2-p7
  { src := 51, dst := 47, base := 0, entries := [⟨0, 4602, 127⟩, ⟨4602, 16938, 0⟩, ⟨16938, 17610, 128⟩, ⟨17610, 23866, 0⟩, ⟨23866, 26074, 128⟩, ⟨26074, 33866, 0⟩, ⟨33866, 36074, 128⟩, ⟨36074, 43866, 0⟩, ⟨43866, 46074, 128⟩, ⟨46074, 50914, 0⟩, ⟨50914, 52098, 128⟩, ⟨52098, 56426, 0⟩, ⟨56426, 57098, 128⟩, ⟨57098, 61938, 0⟩, ⟨61938, 63122, 128⟩, ⟨63122, 72002, 0⟩, ⟨72002, 73186, 128⟩, ⟨73186, 77922, 127⟩, ⟨77922, 90258, 0⟩, ⟨90258, 90930, 128⟩, ⟨90930, 95258, 0⟩, ⟨95258, 99514, 128⟩, ⟨99514, 559498, 127⟩, ⟨559498, 571834, 0⟩, ⟨571834, 576090, 128⟩, ⟨576090, 1004602, 127⟩, ⟨1004602, 1016938, 0⟩, ⟨1016938, 1017610, 128⟩, ⟨1017610, 1023866, 0⟩, ⟨1023866, 1026074, 128⟩, ⟨1026074, 1033866, 0⟩, ⟨1033866, 1036074, 128⟩, ⟨1036074, 1043866, 0⟩, ⟨1043866, 1046074, 128⟩, ⟨1046074, 1050914, 0⟩, ⟨1050914, 1052098, 128⟩, ⟨1052098, 1056426, 0⟩, ⟨1056426, 1057098, 128⟩, ⟨1057098, 1061938, 0⟩, ⟨1061938, 1063122, 128⟩, ⟨1063122, 1072002, 0⟩, ⟨1072002, 1073186, 128⟩, ⟨1073186, 1077922, 127⟩, ⟨1077922, 1090258, 0⟩, ⟨1090258, 1090930, 128⟩, ⟨1090930, 2000000, 127⟩] },
  -- L2-SW-2-p5
  { src := 51, dst := 56, base := 0, entries := [⟨0, 13067, 127⟩, ⟨13067, 25403, 0⟩, ⟨25403, 27611, 128⟩, ⟨27611, 30403, 0⟩, ⟨30403, 32611, 128⟩, ⟨32611, 38867, 0⟩, ⟨38867, 39539, 128⟩, ⟨39539, 1013067, 127⟩, ⟨1013067, 1025403, 0⟩, ⟨1025403, 1027611, 128⟩, ⟨1027611, 1030403, 0⟩, ⟨1030403, 1032611, 128⟩, ⟨1032611, 1038867, 0⟩, ⟨1038867, 1039539, 128⟩, ⟨1039539, 2000000, 127⟩] },
  -- L2-SW-2-p0
  { src := 51, dst := 53, base := 0, entries := [⟨0, 32714, 127⟩, ⟨32714, 45050, 0⟩, ⟨45050, 46234, 128⟩, ⟨46234, 1032714, 127⟩, ⟨1032714, 1045050, 0⟩, ⟨1045050, 1046234, 128⟩, ⟨1046234, 2000000, 127⟩] },
  -- L2-SW-3-p3
  { src := 56, dst := 57, base := 0, entries := [⟨0, 23425, 127⟩, ⟨23425, 35761, 0⟩, ⟨35761, 37969, 128⟩, ⟨37969, 1023425, 127⟩, ⟨1023425, 1035761, 0⟩, ⟨1035761, 1037969, 128⟩, ⟨1037969, 2000000, 127⟩] },
  -- L2-SW-3-p7
  { src := 56, dst := 51, base := 0, entries := [⟨0, 780, 127⟩, ⟨780, 13116, 0⟩, ⟨13116, 13788, 128⟩, ⟨13788, 18508, 0⟩, ⟨18508, 20716, 128⟩, ⟨20716, 28508, 0⟩, ⟨28508, 30716, 128⟩, ⟨30716, 34244, 127⟩, ⟨34244, 46580, 0⟩, ⟨46580, 47764, 128⟩, ⟨47764, 52604, 0⟩, ⟨52604, 53276, 128⟩, ⟨53276, 57604, 0⟩, ⟨57604, 58788, 128⟩, ⟨58788, 75516, 127⟩, ⟨75516, 87852, 0⟩, ⟨87852, 92108, 128⟩, ⟨92108, 1000780, 127⟩, ⟨1000780, 1013116, 0⟩, ⟨1013116, 1013788, 128⟩, ⟨1013788, 1018508, 0⟩, ⟨1018508, 1020716, 128⟩, ⟨1020716, 1028508, 0⟩, ⟨1028508, 1030716, 128⟩, ⟨1030716, 1034244, 127⟩, ⟨1034244, 1046580, 0⟩, ⟨1046580, 1047764, 128⟩, ⟨1047764, 1052604, 0⟩, ⟨1052604, 1053276, 128⟩, ⟨1053276, 1057604, 0⟩, ⟨1057604, 1058788, 128⟩, ⟨1058788, 2000000, 127⟩] },
  -- L2-SW-3-p5
  { src := 56, dst := 61, base := 0, entries := [⟨0, 18425, 127⟩, ⟨18425, 30761, 0⟩, ⟨30761, 32969, 128⟩, ⟨32969, 42689, 0⟩, ⟨42689, 43361, 128⟩, ⟨43361, 1018425, 127⟩, ⟨1018425, 1030761, 0⟩, ⟨1030761, 1032969, 128⟩, ⟨1032969, 1042689, 0⟩, ⟨1042689, 1043361, 128⟩, ⟨1043361, 2000000, 127⟩] },
  -- L2-SW-3-p0
  { src := 56, dst := 58, base := 0, entries := [⟨0, 17356, 127⟩, ⟨17356, 29692, 0⟩, ⟨29692, 30876, 128⟩, ⟨30876, 1017356, 127⟩, ⟨1017356, 1029692, 0⟩, ⟨1029692, 1030876, 128⟩, ⟨1030876, 2000000, 127⟩] },
  -- L2-SW-4-p0
  { src := 61, dst := 63, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 23783, 127⟩, ⟨23783, 36119, 0⟩, ⟨36119, 38327, 128⟩, ⟨38327, 46511, 0⟩, ⟨46511, 47183, 128⟩, ⟨47183, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1023783, 127⟩, ⟨1023783, 1036119, 0⟩, ⟨1036119, 1038327, 128⟩, ⟨1038327, 1046511, 0⟩, ⟨1046511, 1047183, 128⟩, ⟨1047183, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L2-SW-4-p7
  { src := 61, dst := 56, base := 0, entries := [⟨0, 814, 127⟩, ⟨814, 13150, 0⟩, ⟨13150, 15358, 128⟩, ⟨15358, 29910, 127⟩, ⟨29910, 42246, 0⟩, ⟨42246, 43430, 128⟩, ⟨43430, 48782, 0⟩, ⟨48782, 49454, 128⟩, ⟨49454, 1000814, 127⟩, ⟨1000814, 1013150, 0⟩, ⟨1013150, 1015358, 128⟩, ⟨1015358, 1029910, 127⟩, ⟨1029910, 1042246, 0⟩, ⟨1042246, 1043430, 128⟩, ⟨1043430, 1048782, 0⟩, ⟨1048782, 1049454, 128⟩, ⟨1049454, 2000000, 127⟩] },
  -- L2-SW-5-p3
  { src := 66, dst := 67, base := 0, entries := [⟨0, 25991, 127⟩, ⟨25991, 38327, 0⟩, ⟨38327, 40535, 128⟩, ⟨40535, 1025991, 127⟩, ⟨1025991, 1038327, 0⟩, ⟨1038327, 1040535, 128⟩, ⟨1040535, 2000000, 127⟩] },
  -- L2-SW-5-p0
  { src := 66, dst := 71, base := 0, entries := [⟨0, 5814, 127⟩, ⟨5814, 18150, 0⟩, ⟨18150, 20358, 128⟩, ⟨20358, 45998, 127⟩, ⟨45998, 58334, 0⟩, ⟨58334, 59518, 128⟩, ⟨59518, 64870, 0⟩, ⟨64870, 65542, 128⟩, ⟨65542, 75366, 127⟩, ⟨75366, 87702, 0⟩, ⟨87702, 91958, 128⟩, ⟨91958, 1005814, 127⟩, ⟨1005814, 1018150, 0⟩, ⟨1018150, 1020358, 128⟩, ⟨1020358, 1045998, 127⟩, ⟨1045998, 1058334, 0⟩, ⟨1058334, 1059518, 128⟩, ⟨1059518, 1064870, 0⟩, ⟨1064870, 1065542, 128⟩, ⟨1065542, 2000000, 127⟩] }
]
def ports12 : List AutoTSN.Port := [
  -- L2-SW-5-p7
  { src := 66, dst := 68, base := 0, entries := [⟨0, 6998, 127⟩, ⟨6998, 19334, 0⟩, ⟨19334, 20518, 128⟩, ⟨20518, 1006998, 127⟩, ⟨1006998, 1019334, 0⟩, ⟨1019334, 1020518, 128⟩, ⟨1020518, 2000000, 127⟩] },
  -- L2-SW-6-p3
  { src := 71, dst := 72, base := 0, entries := [⟨0, 25633, 127⟩, ⟨25633, 37969, 0⟩, ⟨37969, 40177, 128⟩, ⟨40177, 1025633, 127⟩, ⟨1025633, 1037969, 0⟩, ⟨1037969, 1040177, 128⟩, ⟨1040177, 2000000, 127⟩] },
  -- L2-SW-6-p4
  { src := 71, dst := 66, base := 0, entries := [⟨0, 20633, 127⟩, ⟨20633, 32969, 0⟩, ⟨32969, 35177, 128⟩, ⟨35177, 1020633, 127⟩, ⟨1020633, 1032969, 0⟩, ⟨1032969, 1035177, 128⟩, ⟨1035177, 2000000, 127⟩] },
  -- L2-SW-6-p0
  { src := 71, dst := 76, base := 0, entries := [⟨0, 11172, 127⟩, ⟨11172, 23508, 0⟩, ⟨23508, 25716, 128⟩, ⟨25716, 33508, 0⟩, ⟨33508, 35716, 128⟩, ⟨35716, 50332, 127⟩, ⟨50332, 62668, 0⟩, ⟨62668, 63852, 128⟩, ⟨63852, 68692, 0⟩, ⟨68692, 69364, 128⟩, ⟨69364, 73692, 0⟩, ⟨73692, 74876, 128⟩, ⟨74876, 79716, 0⟩, ⟨79716, 80388, 128⟩, ⟨80388, 82772, 127⟩, ⟨82772, 95108, 0⟩, ⟨95108, 99364, 128⟩, ⟨99364, 100108, 0⟩, ⟨100108, 104364, 128⟩, ⟨104364, 1011172, 127⟩, ⟨1011172, 1023508, 0⟩, ⟨1023508, 1025716, 128⟩, ⟨1025716, 1033508, 0⟩, ⟨1033508, 1035716, 128⟩, ⟨1035716, 1050332, 127⟩, ⟨1050332, 1062668, 0⟩, ⟨1062668, 1063852, 128⟩, ⟨1063852, 1068692, 0⟩, ⟨1068692, 1069364, 128⟩, ⟨1069364, 1073692, 0⟩, ⟨1073692, 1074876, 128⟩, ⟨1074876, 1079716, 0⟩, ⟨1079716, 1080388, 128⟩, ⟨1080388, 2000000, 127⟩] },
  -- L2-SW-6-p7
  { src := 71, dst := 73, base := 0, entries := [⟨0, 22356, 127⟩, ⟨22356, 34692, 0⟩, ⟨34692, 35876, 128⟩, ⟨35876, 1022356, 127⟩, ⟨1022356, 1034692, 0⟩, ⟨1034692, 1035876, 128⟩, ⟨1035876, 2000000, 127⟩] },
  -- L2-SW-7-p4
  { src := 76, dst := 71, base := 0, entries := [⟨0, 15275, 127⟩, ⟨15275, 27611, 0⟩, ⟨27611, 29819, 128⟩, ⟨29819, 32611, 0⟩, ⟨32611, 34819, 128⟩, ⟨34819, 1015275, 127⟩, ⟨1015275, 1027611, 0⟩, ⟨1027611, 1029819, 128⟩, ⟨1029819, 1032611, 0⟩, ⟨1032611, 1034819, 128⟩, ⟨1034819, 2000000, 127⟩] },
  -- L2-SW-7-p0
  { src := 76, dst := 80, base := 0, entries := [⟨0, 16530, 127⟩, ⟨16530, 28866, 0⟩, ⟨28866, 31074, 128⟩, ⟨31074, 38866, 0⟩, ⟨38866, 41074, 128⟩, ⟨41074, 43866, 0⟩, ⟨43866, 56026, 128⟩, ⟨56026, 67002, 0⟩, ⟨67002, 68186, 128⟩, ⟨68186, 72514, 0⟩, ⟨72514, 73186, 128⟩, ⟨73186, 78026, 0⟩, ⟨78026, 79210, 128⟩, ⟨79210, 83538, 0⟩, ⟨83538, 84210, 128⟩, ⟨84210, 88538, 0⟩, ⟨88538, 89722, 128⟩, ⟨89722, 97514, 0⟩, ⟨97514, 99722, 128⟩, ⟨99722, 102514, 0⟩, ⟨102514, 106770, 128⟩, ⟨106770, 107514, 0⟩, ⟨107514, 111770, 128⟩, ⟨111770, 531530, 127⟩, ⟨531530, 543866, 0⟩, ⟨543866, 556026, 128⟩, ⟨556026, 1016530, 127⟩, ⟨1016530, 1028866, 0⟩, ⟨1028866, 1031074, 128⟩, ⟨1031074, 1038866, 0⟩, ⟨1038866, 1041074, 128⟩, ⟨1041074, 1043866, 0⟩, ⟨1043866, 1056026, 128⟩, ⟨1056026, 1067002, 0⟩, ⟨1067002, 1068186, 128⟩, ⟨1068186, 1072514, 0⟩, ⟨1072514, 1073186, 128⟩, ⟨1073186, 1078026, 0⟩, ⟨1078026, 1079210, 128⟩, ⟨1079210, 1083538, 0⟩, ⟨1083538, 1084210, 128⟩, ⟨1084210, 1088538, 0⟩, ⟨1088538, 1089722, 128⟩, ⟨1089722, 1531530, 127⟩, ⟨1531530, 1543866, 0⟩, ⟨1543866, 1556026, 128⟩, ⟨1556026, 2000000, 127⟩] },
  -- L2-SW-8-p3
  { src := 80, dst := 81, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L2-SW-8-p1
  { src := 80, dst := 83, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L2-SW-8-p0
  { src := 80, dst := 42, base := 0, entries := [⟨0, 13424, 127⟩, ⟨13424, 25760, 0⟩, ⟨25760, 26432, 128⟩, ⟨26432, 34224, 0⟩, ⟨34224, 36432, 128⟩, ⟨36432, 44224, 0⟩, ⟨44224, 46432, 128⟩, ⟨46432, 46840, 127⟩, ⟨46840, 59176, 0⟩, ⟨59176, 72520, 128⟩, ⟨72520, 76336, 0⟩, ⟨76336, 77008, 128⟩, ⟨77008, 82360, 0⟩, ⟨82360, 83544, 128⟩, ⟨83544, 87360, 0⟩, ⟨87360, 88032, 128⟩, ⟨88032, 92872, 0⟩, ⟨92872, 94056, 128⟩, ⟨94056, 97872, 0⟩, ⟨97872, 99056, 128⟩, ⟨99056, 102872, 0⟩, ⟨102872, 105080, 128⟩, ⟨105080, 109920, 0⟩, ⟨109920, 114176, 128⟩, ⟨114176, 114920, 0⟩, ⟨114920, 119176, 128⟩, ⟨119176, 546840, 127⟩, ⟨546840, 559176, 0⟩, ⟨559176, 572008, 128⟩, ⟨572008, 1013424, 127⟩, ⟨1013424, 1025760, 0⟩, ⟨1025760, 1026432, 128⟩, ⟨1026432, 1034224, 0⟩, ⟨1034224, 1036432, 128⟩, ⟨1036432, 1044224, 0⟩, ⟨1044224, 1046432, 128⟩, ⟨1046432, 1046840, 127⟩, ⟨1046840, 1059176, 0⟩, ⟨1059176, 1072520, 128⟩, ⟨1072520, 1076336, 0⟩, ⟨1076336, 1077008, 128⟩, ⟨1077008, 1082360, 0⟩, ⟨1082360, 1083544, 128⟩, ⟨1083544, 1087360, 0⟩, ⟨1087360, 1088032, 128⟩, ⟨1088032, 1092872, 0⟩, ⟨1092872, 1094056, 128⟩, ⟨1094056, 1097872, 0⟩, ⟨1097872, 1099056, 128⟩, ⟨1099056, 1546840, 127⟩, ⟨1546840, 1559176, 0⟩, ⟨1559176, 1572008, 128⟩, ⟨1572008, 2000000, 127⟩] }
]
def ports13 : List AutoTSN.Port := [
  -- L2-SW-8-p4
  { src := 80, dst := 76, base := 0, entries := [⟨0, 9917, 127⟩, ⟨9917, 22253, 0⟩, ⟨22253, 24461, 128⟩, ⟨24461, 27253, 0⟩, ⟨27253, 29461, 128⟩, ⟨29461, 1009917, 127⟩, ⟨1009917, 1022253, 0⟩, ⟨1022253, 1024461, 128⟩, ⟨1024461, 1027253, 0⟩, ⟨1027253, 1029461, 128⟩, ⟨1029461, 2000000, 127⟩] },
  -- L2-TST-7-p0
  { src := 78, dst := 76, base := 0, entries := [⟨0, 79945, 127⟩, ⟨79945, 92281, 0⟩, ⟨92281, 94489, 128⟩, ⟨94489, 2000000, 127⟩] },
  -- L2-WC-2-p0
  { src := 53, dst := 51, base := 0, entries := [⟨0, 552217, 127⟩, ⟨552217, 564553, 0⟩, ⟨564553, 568809, 128⟩, ⟨568809, 2000000, 127⟩] },
  -- L2-WC-3-p0
  { src := 58, dst := 56, base := 0, entries := [⟨0, 68235, 127⟩, ⟨68235, 80571, 0⟩, ⟨80571, 84827, 128⟩, ⟨84827, 2000000, 127⟩] },
  -- L2-WC-5-p0
  { src := 68, dst := 66, base := 0, entries := [⟨0, 68085, 127⟩, ⟨68085, 80421, 0⟩, ⟨80421, 84677, 128⟩, ⟨84677, 2000000, 127⟩] },
  -- L2-WC-6-p0
  { src := 73, dst := 71, base := 0, entries := [⟨0, 80491, 127⟩, ⟨80491, 92827, 0⟩, ⟨92827, 97083, 128⟩, ⟨97083, 2000000, 127⟩] },
  -- L3-AGV-8-p0
  { src := 119, dst := 118, base := 0, entries := [⟨0, 107661, 127⟩, ⟨107661, 119997, 0⟩, ⟨119997, 122205, 128⟩, ⟨122205, 2000000, 127⟩] },
  -- L3-CAM-4-p1
  { src := 102, dst := 101, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L3-CAM-6-p0
  { src := 111, dst := 110, base := 0, entries := [⟨0, 6345, 127⟩, ⟨6345, 18681, 0⟩, ⟨18681, 30841, 128⟩, ⟨30841, 506345, 127⟩, ⟨506345, 518681, 0⟩, ⟨518681, 530841, 128⟩, ⟨530841, 1006345, 127⟩, ⟨1006345, 1018681, 0⟩, ⟨1018681, 1030841, 128⟩, ⟨1030841, 1506345, 127⟩, ⟨1506345, 1518681, 0⟩, ⟨1518681, 1530841, 128⟩, ⟨1530841, 2000000, 127⟩] },
  -- L3-CAM-8-p0
  { src := 121, dst := 118, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 3208, 128⟩, ⟨3208, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1003208, 128⟩, ⟨1003208, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L3-DRV-1A-p1
  { src := 90, dst := 89, base := 0, entries := [⟨0, 14822, 0⟩, ⟨14822, 21542, 128⟩, ⟨21542, 891462, 127⟩, ⟨891462, 1014822, 0⟩, ⟨1014822, 1021542, 128⟩, ⟨1021542, 1891462, 127⟩, ⟨1891462, 2000000, 0⟩] },
  -- L3-DRV-1B-p1
  { src := 92, dst := 89, base := 0, entries := [⟨0, 19822, 0⟩, ⟨19822, 26542, 128⟩, ⟨26542, 896462, 127⟩, ⟨896462, 1019822, 0⟩, ⟨1019822, 1026542, 128⟩, ⟨1026542, 1896462, 127⟩, ⟨1896462, 2000000, 0⟩] },
  -- L3-DRV-7A-p0
  { src := 115, dst := 114, base := 0, entries := [⟨0, 439704, 127⟩, ⟨439704, 563064, 0⟩, ⟨563064, 569784, 128⟩, ⟨569784, 1439704, 127⟩, ⟨1439704, 1563064, 0⟩, ⟨1563064, 1569784, 128⟩, ⟨1569784, 2000000, 127⟩] },
  -- L3-DRV-7B-p0
  { src := 117, dst := 114, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L3-EDGE-p0
  { src := 88, dst := 84, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 3208, 128⟩, ⟨3208, 11896, 127⟩, ⟨11896, 24232, 0⟩, ⟨24232, 32392, 128⟩, ⟨32392, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L3-HMI-p1
  { src := 87, dst := 84, base := 0, entries := [⟨0, 124018, 127⟩, ⟨124018, 136354, 0⟩, ⟨136354, 137538, 128⟩, ⟨137538, 2000000, 127⟩] },
  -- L3-IO-1-p1
  { src := 91, dst := 89, base := 0, entries := [⟨0, 76766, 0⟩, ⟨76766, 88606, 128⟩, ⟨88606, 953406, 127⟩, ⟨953406, 1076766, 0⟩, ⟨1076766, 1088606, 128⟩, ⟨1088606, 1953406, 127⟩, ⟨1953406, 2000000, 0⟩] },
  -- L3-IO-2-p1
  { src := 96, dst := 93, base := 0, entries := [⟨0, 52416, 0⟩, ⟨52416, 64256, 128⟩, ⟨64256, 929056, 127⟩, ⟨929056, 1052416, 0⟩, ⟨1052416, 1064256, 128⟩, ⟨1064256, 1929056, 127⟩, ⟨1929056, 2000000, 0⟩] },
  -- L3-IO-3-p1
  { src := 100, dst := 97, base := 0, entries := [⟨0, 43082, 0⟩, ⟨43082, 54922, 128⟩, ⟨54922, 919722, 127⟩, ⟨919722, 1043082, 0⟩, ⟨1043082, 1054922, 128⟩, ⟨1054922, 1919722, 127⟩, ⟨1919722, 2000000, 0⟩] },
  -- L3-IO-4-p0
  { src := 104, dst := 101, base := 0, entries := [⟨0, 27724, 0⟩, ⟨27724, 39564, 128⟩, ⟨39564, 904364, 127⟩, ⟨904364, 1027724, 0⟩, ⟨1027724, 1039564, 128⟩, ⟨1039564, 1904364, 127⟩, ⟨1904364, 2000000, 0⟩] },
  -- L3-IO-5-p0
  { src := 109, dst := 106, base := 0, entries := [⟨0, 48764, 0⟩, ⟨48764, 60604, 128⟩, ⟨60604, 925404, 127⟩, ⟨925404, 1048764, 0⟩, ⟨1048764, 1060604, 128⟩, ⟨1060604, 1925404, 127⟩, ⟨1925404, 2000000, 0⟩] },
  -- L3-IO-6-p0
  { src := 113, dst := 110, base := 0, entries := [⟨0, 58098, 0⟩, ⟨58098, 69938, 128⟩, ⟨69938, 934738, 127⟩, ⟨934738, 1058098, 0⟩, ⟨1058098, 1069938, 128⟩, ⟨1069938, 1934738, 127⟩, ⟨1934738, 2000000, 0⟩] },
  -- L3-IO-7-p0
  { src := 116, dst := 114, base := 0, entries := [⟨0, 67432, 0⟩, ⟨67432, 79272, 128⟩, ⟨79272, 944072, 127⟩, ⟨944072, 1067432, 0⟩, ⟨1067432, 1079272, 128⟩, ⟨1079272, 1944072, 127⟩, ⟨1944072, 2000000, 0⟩] },
  -- L3-IO-8-p0
  { src := 120, dst := 118, base := 0, entries := [⟨0, 81766, 0⟩, ⟨81766, 93606, 128⟩, ⟨93606, 958406, 127⟩, ⟨958406, 1081766, 0⟩, ⟨1081766, 1093606, 128⟩, ⟨1093606, 1958406, 127⟩, ⟨1958406, 2000000, 0⟩] },
  -- L3-LC-4-p1
  { src := 105, dst := 101, base := 0, entries := [⟨0, 39380, 0⟩, ⟨39380, 46100, 128⟩, ⟨46100, 916020, 127⟩, ⟨916020, 1039380, 0⟩, ⟨1039380, 1046100, 128⟩, ⟨1046100, 1916020, 127⟩, ⟨1916020, 2000000, 0⟩] }
]
def ports14 : List AutoTSN.Port := [
  -- L3-PLC-p2
  { src := 85, dst := 84, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 10136, 0⟩, ⟨10136, 14552, 128⟩, ⟨14552, 15136, 0⟩, ⟨15136, 19552, 128⟩, ⟨19552, 20136, 0⟩, ⟨20136, 30504, 128⟩, ⟨30504, 80484, 127⟩, ⟨80484, 92820, 0⟩, ⟨92820, 99284, 128⟩, ⟨99284, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1010136, 0⟩, ⟨1010136, 1014552, 128⟩, ⟨1014552, 1015136, 0⟩, ⟨1015136, 1017344, 128⟩, ⟨1017344, 1020136, 0⟩, ⟨1020136, 1026600, 128⟩, ⟨1026600, 1080484, 127⟩, ⟨1080484, 1092820, 0⟩, ⟨1092820, 1095028, 128⟩, ⟨1095028, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L3-RC-2-p1
  { src := 94, dst := 93, base := 0, entries := [⟨0, 26655, 127⟩, ⟨26655, 38991, 0⟩, ⟨38991, 41199, 128⟩, ⟨41199, 1026655, 127⟩, ⟨1026655, 1038991, 0⟩, ⟨1038991, 1041199, 128⟩, ⟨1041199, 2000000, 127⟩] },
  -- L3-RC-3-p1
  { src := 98, dst := 97, base := 0, entries := [⟨0, 16297, 127⟩, ⟨16297, 28633, 0⟩, ⟨28633, 30841, 128⟩, ⟨30841, 1016297, 127⟩, ⟨1016297, 1028633, 0⟩, ⟨1028633, 1030841, 128⟩, ⟨1030841, 2000000, 127⟩] },
  -- L3-RC-4-p0
  { src := 103, dst := 101, base := 0, entries := [⟨0, 939, 127⟩, ⟨939, 13275, 0⟩, ⟨13275, 15483, 128⟩, ⟨15483, 1000939, 127⟩, ⟨1000939, 1013275, 0⟩, ⟨1013275, 1015483, 128⟩, ⟨1015483, 2000000, 127⟩] },
  -- L3-RC-5-p0
  { src := 107, dst := 106, base := 0, entries := [⟨0, 5939, 127⟩, ⟨5939, 18275, 0⟩, ⟨18275, 20483, 128⟩, ⟨20483, 1005939, 127⟩, ⟨1005939, 1018275, 0⟩, ⟨1018275, 1020483, 128⟩, ⟨1020483, 2000000, 127⟩] },
  -- L3-SPLC-p0
  { src := 86, dst := 84, base := 0, entries := [⟨0, 22160, 0⟩, ⟨22160, 28880, 128⟩, ⟨28880, 898800, 127⟩, ⟨898800, 1022160, 0⟩, ⟨1022160, 1028880, 128⟩, ⟨1028880, 1898800, 127⟩, ⟨1898800, 2000000, 0⟩] },
  -- L3-SW-0-p5
  { src := 84, dst := 325, base := 0, entries := [⟨0, 34173, 127⟩, ⟨34173, 35407, 0⟩, ⟨35407, 36223, 128⟩, ⟨36223, 96809, 127⟩, ⟨96809, 98043, 0⟩, ⟨98043, 98264, 128⟩, ⟨98264, 1028381, 127⟩, ⟨1028381, 1029615, 0⟩, ⟨1029615, 1030041, 128⟩, ⟨1030041, 1096809, 127⟩, ⟨1096809, 1098043, 0⟩, ⟨1098043, 1098264, 128⟩, ⟨1098264, 2000000, 127⟩] },
  -- L3-SW-0-p6
  { src := 84, dst := 88, base := 0, entries := [⟨0, 67460, 127⟩, ⟨67460, 79796, 0⟩, ⟨79796, 91956, 128⟩, ⟨91956, 102299, 0⟩, ⟨102299, 106555, 128⟩, ⟨106555, 567460, 127⟩, ⟨567460, 579796, 0⟩, ⟨579796, 591956, 128⟩, ⟨591956, 1067460, 127⟩, ⟨1067460, 1079796, 0⟩, ⟨1079796, 1091956, 128⟩, ⟨1091956, 1567460, 127⟩, ⟨1567460, 1579796, 0⟩, ⟨1579796, 1591956, 128⟩, ⟨1591956, 2000000, 127⟩] },
  -- L3-SW-0-p4
  { src := 84, dst := 87, base := 0, entries := [⟨0, 21183, 127⟩, ⟨21183, 33519, 0⟩, ⟨33519, 41679, 128⟩, ⟨41679, 2000000, 127⟩] },
  -- L3-SW-0-p1
  { src := 84, dst := 85, base := 0, entries := [⟨0, 6223, 0⟩, ⟨6223, 8431, 128⟩, ⟨8431, 11591, 0⟩, ⟨11591, 13799, 128⟩, ⟨13799, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 29076, 128⟩, ⟨29076, 33404, 0⟩, ⟨33404, 34076, 128⟩, ⟨34076, 39940, 0⟩, ⟨39940, 42148, 128⟩, ⟨42148, 44940, 0⟩, ⟨44940, 47148, 128⟩, ⟨47148, 49940, 0⟩, ⟨49940, 52148, 128⟩, ⟨52148, 54940, 0⟩, ⟨54940, 57148, 128⟩, ⟨57148, 59940, 0⟩, ⟨59940, 61124, 128⟩, ⟨61124, 70964, 0⟩, ⟨70964, 72148, 128⟩, ⟨72148, 75964, 0⟩, ⟨75964, 77148, 128⟩, ⟨77148, 80980, 0⟩, ⟨80980, 82164, 128⟩, ⟨82164, 85980, 0⟩, ⟨85980, 87164, 128⟩, ⟨87164, 90980, 0⟩, ⟨90980, 92164, 128⟩, ⟨92164, 95980, 0⟩, ⟨95980, 97164, 128⟩, ⟨97164, 100980, 0⟩, ⟨100980, 102164, 128⟩, ⟨102164, 105980, 0⟩, ⟨105980, 106652, 128⟩, ⟨106652, 115588, 0⟩, ⟨115588, 117796, 128⟩, ⟨117796, 120588, 0⟩, ⟨120588, 121260, 128⟩, ⟨121260, 125588, 0⟩, ⟨125588, 126260, 128⟩, ⟨126260, 130588, 0⟩, ⟨130588, 132796, 128⟩, ⟨132796, 135588, 0⟩, ⟨135588, 137796, 128⟩, ⟨137796, 140588, 0⟩, ⟨140588, 141772, 128⟩, ⟨141772, 504622, 127⟩, ⟨504622, 516958, 0⟩, ⟨516958, 519166, 128⟩, ⟨519166, 568132, 127⟩, ⟨568132, 580468, 0⟩, ⟨580468, 581140, 128⟩, ⟨581140, 999255, 127⟩, ⟨999255, 1011591, 0⟩, ⟨1011591, 1013799, 128⟩, ⟨1013799, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1029076, 128⟩, ⟨1029076, 1033404, 0⟩, ⟨1033404, 1034076, 128⟩, ⟨1034076, 1039940, 0⟩, ⟨1039940, 1042148, 128⟩, ⟨1042148, 1044940, 0⟩, ⟨1044940, 1047148, 128⟩, ⟨1047148, 1049940, 0⟩, ⟨1049940, 1052148, 128⟩, ⟨1052148, 1054940, 0⟩, ⟨1054940, 1057148, 128⟩, ⟨1057148, 1059940, 0⟩, ⟨1059940, 1061124, 128⟩, ⟨1061124, 1070964, 0⟩, ⟨1070964, 1072148, 128⟩, ⟨1072148, 1075964, 0⟩, ⟨1075964, 1077148, 128⟩, ⟨1077148, 1080980, 0⟩, ⟨1080980, 1082164, 128⟩, ⟨1082164, 1085980, 0⟩, ⟨1085980, 1087164, 128⟩, ⟨1087164, 1090980, 0⟩, ⟨1090980, 1092164, 128⟩, ⟨1092164, 1095980, 0⟩, ⟨1095980, 1097164, 128⟩, ⟨1097164, 1100980, 0⟩, ⟨1100980, 1102164, 128⟩, ⟨1102164, 1504622, 127⟩, ⟨1504622, 1516958, 0⟩, ⟨1516958, 1519166, 128⟩, ⟨1519166, 1568132, 127⟩, ⟨1568132, 1580468, 0⟩, ⟨1580468, 1581140, 128⟩, ⟨1581140, 1993887, 127⟩, ⟨1993887, 2000000, 0⟩] }
]
def ports15 : List AutoTSN.Port := [
  -- L3-SW-0-p9
  { src := 84, dst := 86, base := 0, entries := [⟨0, 64428, 0⟩, ⟨64428, 71148, 128⟩, ⟨71148, 941068, 127⟩, ⟨941068, 1064428, 0⟩, ⟨1064428, 1071148, 128⟩, ⟨1071148, 1941068, 127⟩, ⟨1941068, 2000000, 0⟩] },
  -- L3-SW-0-p3
  { src := 84, dst := 89, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 15359, 0⟩, ⟨15359, 17567, 128⟩, ⟨17567, 20359, 0⟩, ⟨20359, 22567, 128⟩, ⟨22567, 25359, 0⟩, ⟨25359, 27567, 128⟩, ⟨27567, 31895, 0⟩, ⟨31895, 32567, 128⟩, ⟨32567, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1015359, 0⟩, ⟨1015359, 1017567, 128⟩, ⟨1017567, 1020359, 0⟩, ⟨1020359, 1022567, 128⟩, ⟨1022567, 1025359, 0⟩, ⟨1025359, 1027567, 128⟩, ⟨1027567, 1031895, 0⟩, ⟨1031895, 1032567, 128⟩, ⟨1032567, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] },
  -- L3-SW-0-p11
  { src := 84, dst := 118, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 17567, 0⟩, ⟨17567, 19775, 128⟩, ⟨19775, 22567, 0⟩, ⟨22567, 24775, 128⟩, ⟨24775, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1017567, 0⟩, ⟨1017567, 1019775, 128⟩, ⟨1019775, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L3-SW-1-p1
  { src := 89, dst := 90, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L3-SW-1-p3
  { src := 89, dst := 92, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L3-SW-1-p6
  { src := 89, dst := 84, base := 0, entries := [⟨0, 12246, 127⟩, ⟨12246, 24582, 0⟩, ⟨24582, 25254, 128⟩, ⟨25254, 29582, 0⟩, ⟨29582, 30254, 128⟩, ⟨30254, 34582, 0⟩, ⟨34582, 36790, 128⟩, ⟨36790, 44582, 0⟩, ⟨44582, 46790, 128⟩, ⟨46790, 49582, 0⟩, ⟨49582, 51790, 128⟩, ⟨51790, 55606, 0⟩, ⟨55606, 56790, 128⟩, ⟨56790, 60606, 0⟩, ⟨60606, 61278, 128⟩, ⟨61278, 66630, 0⟩, ⟨66630, 67814, 128⟩, ⟨67814, 71630, 0⟩, ⟨71630, 72814, 128⟩, ⟨72814, 79310, 127⟩, ⟨79310, 91646, 0⟩, ⟨91646, 92830, 128⟩, ⟨92830, 104430, 127⟩, ⟨104430, 116766, 0⟩, ⟨116766, 117438, 128⟩, ⟨117438, 121766, 0⟩, ⟨121766, 122438, 128⟩, ⟨122438, 1012246, 127⟩, ⟨1012246, 1024582, 0⟩, ⟨1024582, 1025254, 128⟩, ⟨1025254, 1029582, 0⟩, ⟨1029582, 1030254, 128⟩, ⟨1030254, 1034582, 0⟩, ⟨1034582, 1036790, 128⟩, ⟨1036790, 1044582, 0⟩, ⟨1044582, 1046790, 128⟩, ⟨1046790, 1049582, 0⟩, ⟨1049582, 1051790, 128⟩, ⟨1051790, 1055606, 0⟩, ⟨1055606, 1056790, 128⟩, ⟨1056790, 1060606, 0⟩, ⟨1060606, 1061278, 128⟩, ⟨1061278, 1066630, 0⟩, ⟨1066630, 1067814, 128⟩, ⟨1067814, 1071630, 0⟩, ⟨1071630, 1072814, 128⟩, ⟨1072814, 1079310, 127⟩, ⟨1079310, 1091646, 0⟩, ⟨1091646, 1092830, 128⟩, ⟨1092830, 2000000, 127⟩] },
  -- L3-SW-1-p7
  { src := 89, dst := 93, base := 0, entries := [⟨0, 8381, 127⟩, ⟨8381, 20717, 0⟩, ⟨20717, 22925, 128⟩, ⟨22925, 25717, 0⟩, ⟨25717, 27925, 128⟩, ⟨27925, 30717, 0⟩, ⟨30717, 32925, 128⟩, ⟨32925, 35717, 0⟩, ⟨35717, 36389, 128⟩, ⟨36389, 1008381, 127⟩, ⟨1008381, 1020717, 0⟩, ⟨1020717, 1022925, 128⟩, ⟨1022925, 1025717, 0⟩, ⟨1025717, 1027925, 128⟩, ⟨1027925, 1030717, 0⟩, ⟨1030717, 1032925, 128⟩, ⟨1032925, 1035717, 0⟩, ⟨1035717, 1036389, 128⟩, ⟨1036389, 2000000, 127⟩] },
  -- L3-SW-2-p1
  { src := 93, dst := 94, base := 0, entries := [⟨0, 23739, 127⟩, ⟨23739, 36075, 0⟩, ⟨36075, 38283, 128⟩, ⟨38283, 1023739, 127⟩, ⟨1023739, 1036075, 0⟩, ⟨1036075, 1038283, 128⟩, ⟨1038283, 2000000, 127⟩] },
  -- L3-SW-2-p5
  { src := 93, dst := 89, base := 0, entries := [⟨0, 16888, 127⟩, ⟨16888, 29224, 0⟩, ⟨29224, 31432, 128⟩, ⟨31432, 39224, 0⟩, ⟨39224, 41432, 128⟩, ⟨41432, 44224, 0⟩, ⟨44224, 46432, 128⟩, ⟨46432, 51272, 0⟩, ⟨51272, 52456, 128⟩, ⟨52456, 56784, 0⟩, ⟨56784, 57456, 128⟩, ⟨57456, 62296, 0⟩, ⟨62296, 63480, 128⟩, ⟨63480, 67296, 0⟩, ⟨67296, 68480, 128⟩, ⟨68480, 100608, 127⟩, ⟨100608, 112944, 0⟩, ⟨112944, 113616, 128⟩, ⟨113616, 117944, 0⟩, ⟨117944, 118616, 128⟩, ⟨118616, 1016888, 127⟩, ⟨1016888, 1029224, 0⟩, ⟨1029224, 1031432, 128⟩, ⟨1031432, 1039224, 0⟩, ⟨1039224, 1041432, 128⟩, ⟨1041432, 1044224, 0⟩, ⟨1044224, 1046432, 128⟩, ⟨1046432, 1051272, 0⟩, ⟨1051272, 1052456, 128⟩, ⟨1052456, 1056784, 0⟩, ⟨1056784, 1057456, 128⟩, ⟨1057456, 1062296, 0⟩, ⟨1062296, 1063480, 128⟩, ⟨1063480, 1067296, 0⟩, ⟨1067296, 1068480, 128⟩, ⟨1068480, 2000000, 127⟩] }
]
def ports16 : List AutoTSN.Port := [
  -- L3-SW-2-p7
  { src := 93, dst := 97, base := 0, entries := [⟨0, 13739, 127⟩, ⟨13739, 26075, 0⟩, ⟨26075, 28283, 128⟩, ⟨28283, 31075, 0⟩, ⟨31075, 33283, 128⟩, ⟨33283, 39539, 0⟩, ⟨39539, 40211, 128⟩, ⟨40211, 1013739, 127⟩, ⟨1013739, 1026075, 0⟩, ⟨1026075, 1028283, 128⟩, ⟨1028283, 1031075, 0⟩, ⟨1031075, 1033283, 128⟩, ⟨1033283, 1039539, 0⟩, ⟨1039539, 1040211, 128⟩, ⟨1040211, 2000000, 127⟩] },
  -- L3-SW-3-p1
  { src := 97, dst := 98, base := 0, entries := [⟨0, 24097, 127⟩, ⟨24097, 36433, 0⟩, ⟨36433, 38641, 128⟩, ⟨38641, 1024097, 127⟩, ⟨1024097, 1036433, 0⟩, ⟨1036433, 1038641, 128⟩, ⟨1038641, 2000000, 127⟩] },
  -- L3-SW-3-p5
  { src := 97, dst := 93, base := 0, entries := [⟨0, 11530, 127⟩, ⟨11530, 23866, 0⟩, ⟨23866, 26074, 128⟩, ⟨26074, 33866, 0⟩, ⟨33866, 36074, 128⟩, ⟨36074, 46938, 0⟩, ⟨46938, 48122, 128⟩, ⟨48122, 52962, 0⟩, ⟨52962, 53634, 128⟩, ⟨53634, 57962, 0⟩, ⟨57962, 59146, 128⟩, ⟨59146, 96786, 127⟩, ⟨96786, 109122, 0⟩, ⟨109122, 109794, 128⟩, ⟨109794, 1011530, 127⟩, ⟨1011530, 1023866, 0⟩, ⟨1023866, 1026074, 128⟩, ⟨1026074, 1033866, 0⟩, ⟨1033866, 1036074, 128⟩, ⟨1036074, 1046938, 0⟩, ⟨1046938, 1048122, 128⟩, ⟨1048122, 1052962, 0⟩, ⟨1052962, 1053634, 128⟩, ⟨1053634, 1057962, 0⟩, ⟨1057962, 1059146, 128⟩, ⟨1059146, 2000000, 127⟩] },
  -- L3-SW-3-p7
  { src := 97, dst := 101, base := 0, entries := [⟨0, 19097, 127⟩, ⟨19097, 31433, 0⟩, ⟨31433, 33641, 128⟩, ⟨33641, 43361, 0⟩, ⟨43361, 44033, 128⟩, ⟨44033, 1019097, 127⟩, ⟨1019097, 1031433, 0⟩, ⟨1031433, 1033641, 128⟩, ⟨1033641, 1043361, 0⟩, ⟨1043361, 1044033, 128⟩, ⟨1044033, 2000000, 127⟩] },
  -- L3-SW-4-p4
  { src := 101, dst := 103, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 24455, 127⟩, ⟨24455, 36791, 0⟩, ⟨36791, 38999, 128⟩, ⟨38999, 47183, 0⟩, ⟨47183, 47855, 128⟩, ⟨47855, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1024455, 127⟩, ⟨1024455, 1036791, 0⟩, ⟨1036791, 1038999, 128⟩, ⟨1038999, 1047183, 0⟩, ⟨1047183, 1047855, 128⟩, ⟨1047855, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L3-SW-4-p5
  { src := 101, dst := 97, base := 0, entries := [⟨0, 6172, 127⟩, ⟨6172, 18508, 0⟩, ⟨18508, 20716, 128⟩, ⟨20716, 30268, 127⟩, ⟨30268, 42604, 0⟩, ⟨42604, 43788, 128⟩, ⟨43788, 49140, 0⟩, ⟨49140, 49812, 128⟩, ⟨49812, 1006172, 127⟩, ⟨1006172, 1018508, 0⟩, ⟨1018508, 1020716, 128⟩, ⟨1020716, 1030268, 127⟩, ⟨1030268, 1042604, 0⟩, ⟨1042604, 1043788, 128⟩, ⟨1043788, 1049140, 0⟩, ⟨1049140, 1049812, 128⟩, ⟨1049812, 2000000, 127⟩] },
  -- L3-SW-5-p1
  { src := 106, dst := 107, base := 0, entries := [⟨0, 26663, 127⟩, ⟨26663, 38999, 0⟩, ⟨38999, 41207, 128⟩, ⟨41207, 1026663, 127⟩, ⟨1026663, 1038999, 0⟩, ⟨1038999, 1041207, 128⟩, ⟨1041207, 2000000, 127⟩] },
  -- L3-SW-5-p4
  { src := 106, dst := 110, base := 0, entries := [⟨0, 11172, 127⟩, ⟨11172, 23508, 0⟩, ⟨23508, 25716, 128⟩, ⟨25716, 51308, 127⟩, ⟨51308, 63644, 0⟩, ⟨63644, 64828, 128⟩, ⟨64828, 78356, 127⟩, ⟨78356, 90692, 0⟩, ⟨90692, 91364, 128⟩, ⟨91364, 1011172, 127⟩, ⟨1011172, 1023508, 0⟩, ⟨1023508, 1025716, 128⟩, ⟨1025716, 1051308, 127⟩, ⟨1051308, 1063644, 0⟩, ⟨1063644, 1064828, 128⟩, ⟨1064828, 2000000, 127⟩] },
  -- L3-SW-6-p0
  { src := 110, dst := 106, base := 0, entries := [⟨0, 21305, 127⟩, ⟨21305, 33641, 0⟩, ⟨33641, 35849, 128⟩, ⟨35849, 1021305, 127⟩, ⟨1021305, 1033641, 0⟩, ⟨1033641, 1035849, 128⟩, ⟨1035849, 2000000, 127⟩] },
  -- L3-SW-6-p4
  { src := 110, dst := 114, base := 0, entries := [⟨0, 16530, 127⟩, ⟨16530, 28866, 0⟩, ⟨28866, 31074, 128⟩, ⟨31074, 33866, 0⟩, ⟨33866, 46026, 128⟩, ⟨46026, 55642, 127⟩, ⟨55642, 67978, 0⟩, ⟨67978, 69162, 128⟩, ⟨69162, 72978, 0⟩, ⟨72978, 74162, 128⟩, ⟨74162, 82178, 127⟩, ⟨82178, 94514, 0⟩, ⟨94514, 95186, 128⟩, ⟨95186, 99514, 0⟩, ⟨99514, 101722, 128⟩, ⟨101722, 521530, 127⟩, ⟨521530, 533866, 0⟩, ⟨533866, 546026, 128⟩, ⟨546026, 1016530, 127⟩, ⟨1016530, 1028866, 0⟩, ⟨1028866, 1031074, 128⟩, ⟨1031074, 1033866, 0⟩, ⟨1033866, 1046026, 128⟩, ⟨1046026, 1055642, 127⟩, ⟨1055642, 1067978, 0⟩, ⟨1067978, 1069162, 128⟩, ⟨1069162, 1072978, 0⟩, ⟨1072978, 1074162, 128⟩, ⟨1074162, 1521530, 127⟩, ⟨1521530, 1533866, 0⟩, ⟨1533866, 1546026, 128⟩, ⟨1546026, 2000000, 127⟩] },
  -- L3-SW-7-p1
  { src := 114, dst := 115, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 19051, 128⟩, ⟨19051, 888971, 127⟩, ⟨888971, 1012331, 0⟩, ⟨1012331, 1019051, 128⟩, ⟨1019051, 1888971, 127⟩, ⟨1888971, 2000000, 0⟩] },
  -- L3-SW-7-p3
  { src := 114, dst := 117, base := 0, entries := [⟨0, 17331, 0⟩, ⟨17331, 24051, 128⟩, ⟨24051, 893971, 127⟩, ⟨893971, 1017331, 0⟩, ⟨1017331, 1024051, 128⟩, ⟨1024051, 1893971, 127⟩, ⟨1893971, 2000000, 0⟩] },
  -- L3-SW-7-p0
  { src := 114, dst := 110, base := 0, entries := [⟨0, 15947, 127⟩, ⟨15947, 28283, 0⟩, ⟨28283, 30491, 128⟩, ⟨30491, 1015947, 127⟩, ⟨1015947, 1028283, 0⟩, ⟨1028283, 1030491, 128⟩, ⟨1030491, 2000000, 127⟩] }
]
def ports17 : List AutoTSN.Port := [
  -- L3-SW-7-p4
  { src := 114, dst := 118, base := 0, entries := [⟨0, 3424, 127⟩, ⟨3424, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 21888, 127⟩, ⟨21888, 34224, 0⟩, ⟨34224, 36432, 128⟩, ⟨36432, 36840, 127⟩, ⟨36840, 49176, 0⟩, ⟨49176, 61336, 128⟩, ⟨61336, 72312, 0⟩, ⟨72312, 73496, 128⟩, ⟨73496, 77312, 0⟩, ⟨77312, 78496, 128⟩, ⟨78496, 82312, 0⟩, ⟨82312, 83496, 128⟩, ⟨83496, 86000, 127⟩, ⟨86000, 98336, 0⟩, ⟨98336, 99008, 128⟩, ⟨99008, 104872, 0⟩, ⟨104872, 107080, 128⟩, ⟨107080, 536840, 127⟩, ⟨536840, 549176, 0⟩, ⟨549176, 561336, 128⟩, ⟨561336, 572824, 0⟩, ⟨572824, 573496, 128⟩, ⟨573496, 1003424, 127⟩, ⟨1003424, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1021888, 127⟩, ⟨1021888, 1034224, 0⟩, ⟨1034224, 1036432, 128⟩, ⟨1036432, 1036840, 127⟩, ⟨1036840, 1049176, 0⟩, ⟨1049176, 1061336, 128⟩, ⟨1061336, 1072312, 0⟩, ⟨1072312, 1073496, 128⟩, ⟨1073496, 1077312, 0⟩, ⟨1077312, 1078496, 128⟩, ⟨1078496, 1082312, 0⟩, ⟨1082312, 1083496, 128⟩, ⟨1083496, 1536840, 127⟩, ⟨1536840, 1549176, 0⟩, ⟨1549176, 1561336, 128⟩, ⟨1561336, 1572824, 0⟩, ⟨1572824, 1573496, 128⟩, ⟨1573496, 2000000, 127⟩] },
  -- L3-SW-8-p1
  { src := 118, dst := 119, base := 0, entries := [⟨0, 15589, 127⟩, ⟨15589, 27925, 0⟩, ⟨27925, 30133, 128⟩, ⟨30133, 2000000, 127⟩] },
  -- L3-SW-8-p4
  { src := 118, dst := 84, base := 0, entries := [⟨0, 6233, 0⟩, ⟨6233, 8441, 128⟩, ⟨8441, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 27246, 127⟩, ⟨27246, 39582, 0⟩, ⟨39582, 41790, 128⟩, ⟨41790, 52150, 127⟩, ⟨52150, 64486, 0⟩, ⟨64486, 77830, 128⟩, ⟨77830, 81646, 0⟩, ⟨81646, 82830, 128⟩, ⟨82830, 86646, 0⟩, ⟨86646, 87830, 128⟩, ⟨87830, 96646, 0⟩, ⟨96646, 97830, 128⟩, ⟨97830, 102158, 0⟩, ⟨102158, 102830, 128⟩, ⟨102830, 110230, 0⟩, ⟨110230, 112438, 128⟩, ⟨112438, 112894, 127⟩, ⟨112894, 125230, 0⟩, ⟨125230, 127438, 128⟩, ⟨127438, 552150, 127⟩, ⟨552150, 564486, 0⟩, ⟨564486, 577318, 128⟩, ⟨577318, 993897, 127⟩, ⟨993897, 1006233, 0⟩, ⟨1006233, 1008441, 128⟩, ⟨1008441, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1027246, 127⟩, ⟨1027246, 1039582, 0⟩, ⟨1039582, 1041790, 128⟩, ⟨1041790, 1052150, 127⟩, ⟨1052150, 1064486, 0⟩, ⟨1064486, 1077830, 128⟩, ⟨1077830, 1081646, 0⟩, ⟨1081646, 1082830, 128⟩, ⟨1082830, 1086646, 0⟩, ⟨1086646, 1087830, 128⟩, ⟨1087830, 1096646, 0⟩, ⟨1096646, 1097830, 128⟩, ⟨1097830, 1552150, 127⟩, ⟨1552150, 1564486, 0⟩, ⟨1564486, 1577318, 128⟩, ⟨1577318, 1993897, 127⟩, ⟨1993897, 2000000, 0⟩] },
  -- L3-SW-8-p0
  { src := 118, dst := 114, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 22925, 0⟩, ⟨22925, 25133, 128⟩, ⟨25133, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1022925, 0⟩, ⟨1022925, 1025133, 128⟩, ⟨1025133, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L3-TMP-2-p1
  { src := 95, dst := 93, base := 0, entries := [⟨0, 108184, 0⟩, ⟨108184, 114904, 128⟩, ⟨114904, 1984824, 127⟩, ⟨1984824, 2000000, 0⟩] },
  -- L3-TMP-3-p1
  { src := 99, dst := 97, base := 0, entries := [⟨0, 99362, 0⟩, ⟨99362, 106082, 128⟩, ⟨106082, 1976002, 127⟩, ⟨1976002, 2000000, 0⟩] },
  -- L3-TMP-5-p0
  { src := 108, dst := 106, base := 0, entries := [⟨0, 80932, 0⟩, ⟨80932, 87652, 128⟩, ⟨87652, 1957572, 127⟩, ⟨1957572, 2000000, 0⟩] },
  -- L3-TST-6-p0
  { src := 112, dst := 110, base := 0, entries := [⟨0, 81945, 127⟩, ⟨81945, 94281, 0⟩, ⟨94281, 96489, 128⟩, ⟨96489, 2000000, 127⟩] },
  -- L4-AGV-1-p1
  { src := 128, dst := 127, base := 0, entries := [⟨0, 100179, 127⟩, ⟨100179, 112515, 0⟩, ⟨112515, 114723, 128⟩, ⟨114723, 2000000, 127⟩] },
  -- L4-CAM-1-p1
  { src := 130, dst := 127, base := 0, entries := [⟨0, 90179, 127⟩, ⟨90179, 102515, 0⟩, ⟨102515, 104723, 128⟩, ⟨104723, 1090179, 127⟩, ⟨1090179, 1102515, 0⟩, ⟨1102515, 1104723, 128⟩, ⟨1104723, 2000000, 127⟩] },
  -- L4-CAM-4-p1
  { src := 140, dst := 139, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L4-CAM-6-p0
  { src := 150, dst := 148, base := 0, entries := [⟨0, 5575, 0⟩, ⟨5575, 17735, 128⟩, ⟨17735, 493239, 127⟩, ⟨493239, 505575, 0⟩, ⟨505575, 517735, 128⟩, ⟨517735, 993239, 127⟩, ⟨993239, 1005575, 0⟩, ⟨1005575, 1017735, 128⟩, ⟨1017735, 1493239, 127⟩, ⟨1493239, 1505575, 0⟩, ⟨1505575, 1517735, 128⟩, ⟨1517735, 1993239, 127⟩, ⟨1993239, 2000000, 0⟩] },
  -- L4-CAM-7-p0
  { src := 154, dst := 153, base := 0, entries := [⟨0, 20709, 127⟩, ⟨20709, 33045, 0⟩, ⟨33045, 45205, 128⟩, ⟨45205, 520709, 127⟩, ⟨520709, 533045, 0⟩, ⟨533045, 545205, 128⟩, ⟨545205, 1020709, 127⟩, ⟨1020709, 1033045, 0⟩, ⟨1033045, 1045205, 128⟩, ⟨1045205, 1520709, 127⟩, ⟨1520709, 1533045, 0⟩, ⟨1533045, 1545205, 128⟩, ⟨1545205, 2000000, 127⟩] }
]
def ports18 : List AutoTSN.Port := [
  -- L4-CNC-2-p1
  { src := 132, dst := 131, base := 0, entries := [⟨0, 42013, 127⟩, ⟨42013, 54349, 0⟩, ⟨54349, 57229, 128⟩, ⟨57229, 294221, 127⟩, ⟨294221, 306557, 0⟩, ⟨306557, 307229, 128⟩, ⟨307229, 544221, 127⟩, ⟨544221, 556557, 0⟩, ⟨556557, 557229, 128⟩, ⟨557229, 794221, 127⟩, ⟨794221, 806557, 0⟩, ⟨806557, 807229, 128⟩, ⟨807229, 1042013, 127⟩, ⟨1042013, 1054349, 0⟩, ⟨1054349, 1057229, 128⟩, ⟨1057229, 1294221, 127⟩, ⟨1294221, 1306557, 0⟩, ⟨1306557, 1307229, 128⟩, ⟨1307229, 1544221, 127⟩, ⟨1544221, 1556557, 0⟩, ⟨1556557, 1557229, 128⟩, ⟨1557229, 1794221, 127⟩, ⟨1794221, 1806557, 0⟩, ⟨1806557, 1807229, 128⟩, ⟨1807229, 2000000, 127⟩] },
  -- L4-CNC-3-p1
  { src := 136, dst := 135, base := 0, entries := [⟨0, 25631, 127⟩, ⟨25631, 37967, 0⟩, ⟨37967, 40847, 128⟩, ⟨40847, 277839, 127⟩, ⟨277839, 290175, 0⟩, ⟨290175, 290847, 128⟩, ⟨290847, 527839, 127⟩, ⟨527839, 540175, 0⟩, ⟨540175, 540847, 128⟩, ⟨540847, 777839, 127⟩, ⟨777839, 790175, 0⟩, ⟨790175, 790847, 128⟩, ⟨790847, 1025631, 127⟩, ⟨1025631, 1037967, 0⟩, ⟨1037967, 1040847, 128⟩, ⟨1040847, 1277839, 127⟩, ⟨1277839, 1290175, 0⟩, ⟨1290175, 1290847, 128⟩, ⟨1290847, 1527839, 127⟩, ⟨1527839, 1540175, 0⟩, ⟨1540175, 1540847, 128⟩, ⟨1540847, 1777839, 127⟩, ⟨1777839, 1790175, 0⟩, ⟨1790175, 1790847, 128⟩, ⟨1790847, 2000000, 127⟩] },
  -- L4-CNC-5-p1
  { src := 145, dst := 144, base := 0, entries := [⟨0, 54105, 127⟩, ⟨54105, 66441, 0⟩, ⟨66441, 69321, 128⟩, ⟨69321, 306313, 127⟩, ⟨306313, 318649, 0⟩, ⟨318649, 319321, 128⟩, ⟨319321, 556313, 127⟩, ⟨556313, 568649, 0⟩, ⟨568649, 569321, 128⟩, ⟨569321, 806313, 127⟩, ⟨806313, 818649, 0⟩, ⟨818649, 819321, 128⟩, ⟨819321, 1054105, 127⟩, ⟨1054105, 1066441, 0⟩, ⟨1066441, 1069321, 128⟩, ⟨1069321, 1306313, 127⟩, ⟨1306313, 1318649, 0⟩, ⟨1318649, 1319321, 128⟩, ⟨1319321, 1556313, 127⟩, ⟨1556313, 1568649, 0⟩, ⟨1568649, 1569321, 128⟩, ⟨1569321, 1806313, 127⟩, ⟨1806313, 1818649, 0⟩, ⟨1818649, 1819321, 128⟩, ⟨1819321, 2000000, 127⟩] },
  -- L4-DRV-2-p1
  { src := 133, dst := 131, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L4-DRV-3-p1
  { src := 137, dst := 135, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L4-DRV-5-p0
  { src := 146, dst := 144, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L4-DRV-6A-p0
  { src := 149, dst := 148, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L4-DRV-6B-p0
  { src := 152, dst := 148, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 382640, 127⟩, ⟨382640, 506000, 0⟩, ⟨506000, 512720, 128⟩, ⟨512720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1382640, 127⟩, ⟨1382640, 1506000, 0⟩, ⟨1506000, 1512720, 128⟩, ⟨1512720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L4-DRV-8A-p0
  { src := 158, dst := 157, base := 0, entries := [⟨0, 442580, 127⟩, ⟨442580, 565940, 0⟩, ⟨565940, 572660, 128⟩, ⟨572660, 1442580, 127⟩, ⟨1442580, 1565940, 0⟩, ⟨1565940, 1572660, 128⟩, ⟨1572660, 2000000, 127⟩] },
  -- L4-DRV-8B-p0
  { src := 160, dst := 157, base := 0, entries := [⟨0, 18644, 0⟩, ⟨18644, 25364, 128⟩, ⟨25364, 895284, 127⟩, ⟨895284, 1018644, 0⟩, ⟨1018644, 1025364, 128⟩, ⟨1025364, 1895284, 127⟩, ⟨1895284, 2000000, 0⟩] }
]
def ports19 : List AutoTSN.Port := [
  -- L4-EDGE-p0
  { src := 126, dst := 122, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 11368, 128⟩, ⟨11368, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L4-HMI-p1
  { src := 125, dst := 122, base := 0, entries := [⟨0, 116536, 127⟩, ⟨116536, 128872, 0⟩, ⟨128872, 130056, 128⟩, ⟨130056, 2000000, 127⟩] },
  -- L4-IO-1-p1
  { src := 129, dst := 127, base := 0, entries := [⟨0, 45060, 0⟩, ⟨45060, 56900, 128⟩, ⟨56900, 921700, 127⟩, ⟨921700, 1045060, 0⟩, ⟨1045060, 1056900, 128⟩, ⟨1056900, 1921700, 127⟩, ⟨1921700, 2000000, 0⟩] },
  -- L4-IO-2-p1
  { src := 134, dst := 131, base := 0, entries := [⟨0, 28678, 0⟩, ⟨28678, 40518, 128⟩, ⟨40518, 905318, 127⟩, ⟨905318, 1028678, 0⟩, ⟨1028678, 1040518, 128⟩, ⟨1040518, 1905318, 127⟩, ⟨1905318, 2000000, 0⟩] },
  -- L4-IO-3-p1
  { src := 138, dst := 135, base := 0, entries := [⟨0, 19344, 0⟩, ⟨19344, 31184, 128⟩, ⟨31184, 895984, 127⟩, ⟨895984, 1019344, 0⟩, ⟨1019344, 1031184, 128⟩, ⟨1031184, 1895984, 127⟩, ⟨1895984, 2000000, 0⟩] },
  -- L4-IO-4-p0
  { src := 142, dst := 139, base := 0, entries := [⟨0, 10010, 0⟩, ⟨10010, 21850, 128⟩, ⟨21850, 886650, 127⟩, ⟨886650, 1010010, 0⟩, ⟨1010010, 1021850, 128⟩, ⟨1021850, 1886650, 127⟩, ⟨1886650, 2000000, 0⟩] },
  -- L4-IO-5-p0
  { src := 147, dst := 144, base := 0, entries := [⟨0, 47818, 0⟩, ⟨47818, 59658, 128⟩, ⟨59658, 924458, 127⟩, ⟨924458, 1047818, 0⟩, ⟨1047818, 1059658, 128⟩, ⟨1059658, 1924458, 127⟩, ⟨1924458, 2000000, 0⟩] },
  -- L4-IO-6-p0
  { src := 151, dst := 148, base := 0, entries := [⟨0, 57152, 0⟩, ⟨57152, 68992, 128⟩, ⟨68992, 933792, 127⟩, ⟨933792, 1057152, 0⟩, ⟨1057152, 1068992, 128⟩, ⟨1068992, 1933792, 127⟩, ⟨1933792, 2000000, 0⟩] },
  -- L4-IO-7-p0
  { src := 156, dst := 153, base := 0, entries := [⟨0, 74558, 0⟩, ⟨74558, 86398, 128⟩, ⟨86398, 951198, 127⟩, ⟨951198, 1074558, 0⟩, ⟨1074558, 1086398, 128⟩, ⟨1086398, 1951198, 127⟩, ⟨1951198, 2000000, 0⟩] },
  -- L4-IO-8-p0
  { src := 159, dst := 157, base := 0, entries := [⟨0, 83892, 0⟩, ⟨83892, 95732, 128⟩, ⟨95732, 960532, 127⟩, ⟨960532, 1083892, 0⟩, ⟨1083892, 1095732, 128⟩, ⟨1095732, 1960532, 127⟩, ⟨1960532, 2000000, 0⟩] },
  -- L4-LC-4-p1
  { src := 143, dst := 139, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L4-PLC-p1
  { src := 123, dst := 122, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 3880, 128⟩, ⟨3880, 6000, 0⟩, ⟨6000, 8880, 128⟩, ⟨8880, 11672, 0⟩, ⟨11672, 16600, 128⟩, ⟨16600, 19464, 0⟩, ⟨19464, 23880, 128⟩, ⟨23880, 26000, 0⟩, ⟨26000, 37040, 128⟩, ⟨37040, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 503880, 128⟩, ⟨503880, 506000, 0⟩, ⟨506000, 506672, 128⟩, ⟨506672, 984408, 127⟩, ⟨984408, 996744, 0⟩, ⟨996744, 1003880, 128⟩, ⟨1003880, 1006000, 0⟩, ⟨1006000, 1006672, 128⟩, ⟨1006672, 1015928, 0⟩, ⟨1015928, 1016600, 128⟩, ⟨1016600, 1019464, 0⟩, ⟨1019464, 1023880, 128⟩, ⟨1023880, 1026000, 0⟩, ⟨1026000, 1028880, 128⟩, ⟨1028880, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1503880, 128⟩, ⟨1503880, 1506000, 0⟩, ⟨1506000, 1506672, 128⟩, ⟨1506672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L4-RC-4-p0
  { src := 141, dst := 139, base := 0, entries := [⟨0, 10561, 0⟩, ⟨10561, 12769, 128⟩, ⟨12769, 998225, 127⟩, ⟨998225, 1010561, 0⟩, ⟨1010561, 1012769, 128⟩, ⟨1012769, 1998225, 127⟩, ⟨1998225, 2000000, 0⟩] },
  -- L4-SPLC-p0
  { src := 124, dst := 122, base := 0, entries := [⟨0, 8304, 0⟩, ⟨8304, 15024, 128⟩, ⟨15024, 884944, 127⟩, ⟨884944, 1008304, 0⟩, ⟨1008304, 1015024, 128⟩, ⟨1015024, 1884944, 127⟩, ⟨1884944, 2000000, 0⟩] },
  -- L4-SW-0-p3
  { src := 122, dst := 326, base := 0, entries := [⟨0, 13149, 127⟩, ⟨13149, 14383, 0⟩, ⟨14383, 15199, 128⟩, ⟨15199, 505661, 127⟩, ⟨505661, 506895, 0⟩, ⟨506895, 507116, 128⟩, ⟨507116, 1002781, 127⟩, ⟨1002781, 1004015, 0⟩, ⟨1004015, 1004441, 128⟩, ⟨1004441, 1505661, 127⟩, ⟨1505661, 1506895, 0⟩, ⟨1506895, 1507116, 128⟩, ⟨1507116, 2000000, 127⟩] },
  -- L4-SW-0-p6
  { src := 122, dst := 126, base := 0, entries := [⟨0, 6607, 127⟩, ⟨6607, 18943, 0⟩, ⟨18943, 23199, 128⟩, ⟨23199, 54354, 127⟩, ⟨54354, 66690, 0⟩, ⟨66690, 91010, 128⟩, ⟨91010, 554354, 127⟩, ⟨554354, 566690, 0⟩, ⟨566690, 591010, 128⟩, ⟨591010, 1054354, 127⟩, ⟨1054354, 1066690, 0⟩, ⟨1066690, 1091010, 128⟩, ⟨1091010, 1554354, 127⟩, ⟨1554354, 1566690, 0⟩, ⟨1566690, 1591010, 128⟩, ⟨1591010, 2000000, 127⟩] },
  -- L4-SW-0-p4
  { src := 122, dst := 125, base := 0, entries := [⟨0, 27719, 127⟩, ⟨27719, 40055, 0⟩, ⟨40055, 48215, 128⟩, ⟨48215, 2000000, 127⟩] }
]
def ports20 : List AutoTSN.Port := [
  -- L4-SW-0-p0
  { src := 122, dst := 123, base := 0, entries := [⟨0, 6223, 0⟩, ⟨6223, 8431, 128⟩, ⟨8431, 14926, 0⟩, ⟨14926, 17134, 128⟩, ⟨17134, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 37226, 0⟩, ⟨37226, 39434, 128⟩, ⟨39434, 42226, 0⟩, ⟨42226, 43410, 128⟩, ⟨43410, 47226, 0⟩, ⟨47226, 48410, 128⟩, ⟨48410, 52226, 0⟩, ⟨52226, 53410, 128⟩, ⟨53410, 59274, 0⟩, ⟨59274, 61482, 128⟩, ⟨61482, 64274, 0⟩, ⟨64274, 65458, 128⟩, ⟨65458, 70298, 0⟩, ⟨70298, 72506, 128⟩, ⟨72506, 80034, 0⟩, ⟨80034, 81218, 128⟩, ⟨81218, 85034, 0⟩, ⟨85034, 86218, 128⟩, ⟨86218, 93106, 0⟩, ⟨93106, 95314, 128⟩, ⟨95314, 98106, 0⟩, ⟨98106, 99290, 128⟩, ⟨99290, 103106, 0⟩, ⟨103106, 104290, 128⟩, ⟨104290, 108106, 0⟩, ⟨108106, 110314, 128⟩, ⟨110314, 113106, 0⟩, ⟨113106, 115314, 128⟩, ⟨115314, 118106, 0⟩, ⟨118106, 120314, 128⟩, ⟨120314, 123106, 0⟩, ⟨123106, 125314, 128⟩, ⟨125314, 133106, 0⟩, ⟨133106, 134290, 128⟩, ⟨134290, 509890, 127⟩, ⟨509890, 522226, 0⟩, ⟨522226, 522898, 128⟩, ⟨522898, 527226, 0⟩, ⟨527226, 527898, 128⟩, ⟨527898, 567186, 127⟩, ⟨567186, 579522, 0⟩, ⟨579522, 580194, 128⟩, ⟨580194, 1009890, 127⟩, ⟨1009890, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1037226, 0⟩, ⟨1037226, 1039434, 128⟩, ⟨1039434, 1042226, 0⟩, ⟨1042226, 1043410, 128⟩, ⟨1043410, 1047226, 0⟩, ⟨1047226, 1048410, 128⟩, ⟨1048410, 1052226, 0⟩, ⟨1052226, 1053410, 128⟩, ⟨1053410, 1059274, 0⟩, ⟨1059274, 1061482, 128⟩, ⟨1061482, 1064274, 0⟩, ⟨1064274, 1065458, 128⟩, ⟨1065458, 1070298, 0⟩, ⟨1070298, 1072506, 128⟩, ⟨1072506, 1080034, 0⟩, ⟨1080034, 1081218, 128⟩, ⟨1081218, 1085034, 0⟩, ⟨1085034, 1086218, 128⟩, ⟨1086218, 1093106, 0⟩, ⟨1093106, 1095314, 128⟩, ⟨1095314, 1098106, 0⟩, ⟨1098106, 1099290, 128⟩, ⟨1099290, 1103106, 0⟩, ⟨1103106, 1104290, 128⟩, ⟨1104290, 1108106, 0⟩, ⟨1108106, 1110314, 128⟩, ⟨1110314, 1113106, 0⟩, ⟨1113106, 1115314, 128⟩, ⟨1115314, 1509890, 127⟩, ⟨1509890, 1522226, 0⟩, ⟨1522226, 1522898, 128⟩, ⟨1522898, 1527226, 0⟩, ⟨1527226, 1527898, 128⟩, ⟨1527898, 1567186, 127⟩, ⟨1567186, 1579522, 0⟩, ⟨1579522, 1580194, 128⟩, ⟨1580194, 1993887, 127⟩, ⟨1993887, 2000000, 0⟩] },
  -- L4-SW-0-p11
  { src := 122, dst := 124, base := 0, entries := [⟨0, 26048, 0⟩, ⟨26048, 32768, 128⟩, ⟨32768, 902688, 127⟩, ⟨902688, 1026048, 0⟩, ⟨1026048, 1032768, 128⟩, ⟨1032768, 1902688, 127⟩, ⟨1902688, 2000000, 0⟩] },
  -- L4-SW-0-p1
  { src := 122, dst := 127, base := 0, entries := [⟨0, 6895, 0⟩, ⟨6895, 9103, 128⟩, ⟨9103, 11895, 0⟩, ⟨11895, 14103, 128⟩, ⟨14103, 18039, 0⟩, ⟨18039, 18711, 128⟩, ⟨18711, 26895, 0⟩, ⟨26895, 29103, 128⟩, ⟨29103, 31895, 0⟩, ⟨31895, 34103, 128⟩, ⟨34103, 994559, 127⟩, ⟨994559, 1006895, 0⟩, ⟨1006895, 1009103, 128⟩, ⟨1009103, 1018039, 0⟩, ⟨1018039, 1018711, 128⟩, ⟨1018711, 1026895, 0⟩, ⟨1026895, 1029103, 128⟩, ⟨1029103, 1031895, 0⟩, ⟨1031895, 1034103, 128⟩, ⟨1034103, 1994559, 127⟩, ⟨1994559, 2000000, 0⟩] },
  -- L4-SW-0-p9
  { src := 122, dst := 157, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 19615, 0⟩, ⟨19615, 20287, 128⟩, ⟨20287, 24687, 0⟩, ⟨24687, 26895, 128⟩, ⟨26895, 29687, 0⟩, ⟨29687, 30359, 128⟩, ⟨30359, 492351, 127⟩, ⟨492351, 504687, 0⟩, ⟨504687, 505359, 128⟩, ⟨505359, 509687, 0⟩, ⟨509687, 510359, 128⟩, ⟨510359, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1019615, 0⟩, ⟨1019615, 1020287, 128⟩, ⟨1020287, 1024687, 0⟩, ⟨1024687, 1026895, 128⟩, ⟨1026895, 1029687, 0⟩, ⟨1029687, 1030359, 128⟩, ⟨1030359, 1492351, 127⟩, ⟨1492351, 1504687, 0⟩, ⟨1504687, 1505359, 128⟩, ⟨1505359, 1509687, 0⟩, ⟨1509687, 1510359, 128⟩, ⟨1510359, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L4-SW-1-p3
  { src := 127, dst := 128, base := 0, entries := [⟨0, 4917, 127⟩, ⟨4917, 17253, 0⟩, ⟨17253, 19461, 128⟩, ⟨19461, 2000000, 127⟩] }
]
def ports21 : List AutoTSN.Port := [
  -- L4-SW-1-p2
  { src := 127, dst := 122, base := 0, entries := [⟨0, 9890, 127⟩, ⟨9890, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 31868, 0⟩, ⟨31868, 34076, 128⟩, ⟨34076, 37892, 0⟩, ⟨37892, 39076, 128⟩, ⟨39076, 42892, 0⟩, ⟨42892, 44076, 128⟩, ⟨44076, 47892, 0⟩, ⟨47892, 49076, 128⟩, ⟨49076, 53916, 0⟩, ⟨53916, 56124, 128⟩, ⟨56124, 59940, 0⟩, ⟨59940, 61124, 128⟩, ⟨61124, 64940, 0⟩, ⟨64940, 67148, 128⟩, ⟨67148, 95412, 127⟩, ⟨95412, 107748, 0⟩, ⟨107748, 109956, 128⟩, ⟨109956, 117748, 0⟩, ⟨117748, 119956, 128⟩, ⟨119956, 1009890, 127⟩, ⟨1009890, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1031868, 0⟩, ⟨1031868, 1034076, 128⟩, ⟨1034076, 1037892, 0⟩, ⟨1037892, 1039076, 128⟩, ⟨1039076, 1042892, 0⟩, ⟨1042892, 1044076, 128⟩, ⟨1044076, 1047892, 0⟩, ⟨1047892, 1049076, 128⟩, ⟨1049076, 1053916, 0⟩, ⟨1053916, 1056124, 128⟩, ⟨1056124, 1059940, 0⟩, ⟨1059940, 1061124, 128⟩, ⟨1061124, 1064940, 0⟩, ⟨1064940, 1067148, 128⟩, ⟨1067148, 1095412, 127⟩, ⟨1095412, 1107748, 0⟩, ⟨1107748, 1109956, 128⟩, ⟨1109956, 2000000, 127⟩] },
  -- L4-SW-1-p5
  { src := 127, dst := 131, base := 0, entries := [⟨0, 12253, 0⟩, ⟨12253, 14461, 128⟩, ⟨14461, 21861, 0⟩, ⟨21861, 22533, 128⟩, ⟨22533, 32253, 0⟩, ⟨32253, 34461, 128⟩, ⟨34461, 37253, 0⟩, ⟨37253, 39461, 128⟩, ⟨39461, 999917, 127⟩, ⟨999917, 1012253, 0⟩, ⟨1012253, 1014461, 128⟩, ⟨1014461, 1021861, 0⟩, ⟨1021861, 1022533, 128⟩, ⟨1022533, 1032253, 0⟩, ⟨1032253, 1034461, 128⟩, ⟨1034461, 1037253, 0⟩, ⟨1037253, 1039461, 128⟩, ⟨1039461, 1999917, 127⟩, ⟨1999917, 2000000, 0⟩] },
  -- L4-SW-2-p0
  { src := 131, dst := 132, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 30275, 127⟩, ⟨30275, 42611, 0⟩, ⟨42611, 44819, 128⟩, ⟨44819, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1030275, 127⟩, ⟨1030275, 1042611, 0⟩, ⟨1042611, 1044819, 128⟩, ⟨1044819, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L4-SW-2-p4
  { src := 131, dst := 133, base := 0, entries := [⟨0, 60254, 0⟩, ⟨60254, 66974, 128⟩, ⟨66974, 186894, 127⟩, ⟨186894, 310254, 0⟩, ⟨310254, 316974, 128⟩, ⟨316974, 436894, 127⟩, ⟨436894, 560254, 0⟩, ⟨560254, 566974, 128⟩, ⟨566974, 686894, 127⟩, ⟨686894, 810254, 0⟩, ⟨810254, 816974, 128⟩, ⟨816974, 936894, 127⟩, ⟨936894, 1060254, 0⟩, ⟨1060254, 1066974, 128⟩, ⟨1066974, 1186894, 127⟩, ⟨1186894, 1310254, 0⟩, ⟨1310254, 1316974, 128⟩, ⟨1316974, 1436894, 127⟩, ⟨1436894, 1560254, 0⟩, ⟨1560254, 1566974, 128⟩, ⟨1566974, 1686894, 127⟩, ⟨1686894, 1810254, 0⟩, ⟨1810254, 1816974, 128⟩, ⟨1816974, 1936894, 127⟩, ⟨1936894, 2000000, 0⟩] },
  -- L4-SW-2-p7
  { src := 131, dst := 127, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 26510, 0⟩, ⟨26510, 28718, 128⟩, ⟨28718, 33558, 0⟩, ⟨33558, 34742, 128⟩, ⟨34742, 38558, 0⟩, ⟨38558, 39742, 128⟩, ⟨39742, 43558, 0⟩, ⟨43558, 44742, 128⟩, ⟨44742, 48558, 0⟩, ⟨48558, 50766, 128⟩, ⟨50766, 59582, 0⟩, ⟨59582, 61790, 128⟩, ⟨61790, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1026510, 0⟩, ⟨1026510, 1028718, 128⟩, ⟨1028718, 1033558, 0⟩, ⟨1033558, 1034742, 128⟩, ⟨1034742, 1038558, 0⟩, ⟨1038558, 1039742, 128⟩, ⟨1039742, 1043558, 0⟩, ⟨1043558, 1044742, 128⟩, ⟨1044742, 1048558, 0⟩, ⟨1048558, 1050766, 128⟩, ⟨1050766, 1059582, 0⟩, ⟨1059582, 1061790, 128⟩, ⟨1061790, 2000000, 127⟩] },
  -- L4-SW-2-p5
  { src := 131, dst := 135, base := 0, entries := [⟨0, 5275, 127⟩, ⟨5275, 17611, 0⟩, ⟨17611, 19819, 128⟩, ⟨19819, 25683, 0⟩, ⟨25683, 26355, 128⟩, ⟨26355, 37611, 0⟩, ⟨37611, 39819, 128⟩, ⟨39819, 1005275, 127⟩, ⟨1005275, 1017611, 0⟩, ⟨1017611, 1019819, 128⟩, ⟨1019819, 1025683, 0⟩, ⟨1025683, 1026355, 128⟩, ⟨1026355, 1037611, 0⟩, ⟨1037611, 1039819, 128⟩, ⟨1039819, 2000000, 127⟩] }
]
def ports22 : List AutoTSN.Port := [
  -- L4-SW-3-p0
  { src := 135, dst := 136, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 30633, 127⟩, ⟨30633, 42969, 0⟩, ⟨42969, 45177, 128⟩, ⟨45177, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1030633, 127⟩, ⟨1030633, 1042969, 0⟩, ⟨1042969, 1045177, 128⟩, ⟨1045177, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L4-SW-3-p4
  { src := 135, dst := 137, base := 0, entries := [⟨0, 43872, 0⟩, ⟨43872, 50592, 128⟩, ⟨50592, 170512, 127⟩, ⟨170512, 293872, 0⟩, ⟨293872, 300592, 128⟩, ⟨300592, 420512, 127⟩, ⟨420512, 543872, 0⟩, ⟨543872, 550592, 128⟩, ⟨550592, 670512, 127⟩, ⟨670512, 793872, 0⟩, ⟨793872, 800592, 128⟩, ⟨800592, 920512, 127⟩, ⟨920512, 1043872, 0⟩, ⟨1043872, 1050592, 128⟩, ⟨1050592, 1170512, 127⟩, ⟨1170512, 1293872, 0⟩, ⟨1293872, 1300592, 128⟩, ⟨1300592, 1420512, 127⟩, ⟨1420512, 1543872, 0⟩, ⟨1543872, 1550592, 128⟩, ⟨1550592, 1670512, 127⟩, ⟨1670512, 1793872, 0⟩, ⟨1793872, 1800592, 128⟩, ⟨1800592, 1920512, 127⟩, ⟨1920512, 2000000, 0⟩] },
  -- L4-SW-3-p7
  { src := 135, dst := 131, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 21152, 0⟩, ⟨21152, 23360, 128⟩, ⟨23360, 29224, 0⟩, ⟨29224, 30408, 128⟩, ⟨30408, 34224, 0⟩, ⟨34224, 35408, 128⟩, ⟨35408, 43200, 0⟩, ⟨43200, 45408, 128⟩, ⟨45408, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1021152, 0⟩, ⟨1021152, 1023360, 128⟩, ⟨1023360, 1029224, 0⟩, ⟨1029224, 1030408, 128⟩, ⟨1030408, 1034224, 0⟩, ⟨1034224, 1035408, 128⟩, ⟨1035408, 1043200, 0⟩, ⟨1043200, 1045408, 128⟩, ⟨1045408, 2000000, 127⟩] },
  -- L4-SW-3-p5
  { src := 135, dst := 139, base := 0, entries := [⟨0, 10633, 127⟩, ⟨10633, 22969, 0⟩, ⟨22969, 25177, 128⟩, ⟨25177, 29505, 0⟩, ⟨29505, 30177, 128⟩, ⟨30177, 1010633, 127⟩, ⟨1010633, 1022969, 0⟩, ⟨1022969, 1025177, 128⟩, ⟨1025177, 1029505, 0⟩, ⟨1029505, 1030177, 128⟩, ⟨1030177, 2000000, 127⟩] },
  -- L4-SW-4-p0
  { src := 139, dst := 141, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 15991, 127⟩, ⟨15991, 28327, 0⟩, ⟨28327, 30535, 128⟩, ⟨30535, 33327, 0⟩, ⟨33327, 33999, 128⟩, ⟨33999, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1015991, 127⟩, ⟨1015991, 1028327, 0⟩, ⟨1028327, 1030535, 128⟩, ⟨1030535, 1033327, 0⟩, ⟨1033327, 1033999, 128⟩, ⟨1033999, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L4-SW-4-p7
  { src := 139, dst := 135, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15794, 0⟩, ⟨15794, 18002, 128⟩, ⟨18002, 24890, 0⟩, ⟨24890, 26074, 128⟩, ⟨26074, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015794, 0⟩, ⟨1015794, 1018002, 128⟩, ⟨1018002, 1024890, 0⟩, ⟨1024890, 1026074, 128⟩, ⟨1026074, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L4-SW-5-p2
  { src := 144, dst := 145, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 33783, 127⟩, ⟨33783, 46119, 0⟩, ⟨46119, 48327, 128⟩, ⟨48327, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1033783, 127⟩, ⟨1033783, 1046119, 0⟩, ⟨1046119, 1048327, 128⟩, ⟨1048327, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L4-SW-5-p6
  { src := 144, dst := 146, base := 0, entries := [⟨0, 72346, 0⟩, ⟨72346, 79066, 128⟩, ⟨79066, 198986, 127⟩, ⟨198986, 322346, 0⟩, ⟨322346, 329066, 128⟩, ⟨329066, 448986, 127⟩, ⟨448986, 572346, 0⟩, ⟨572346, 579066, 128⟩, ⟨579066, 698986, 127⟩, ⟨698986, 822346, 0⟩, ⟨822346, 829066, 128⟩, ⟨829066, 948986, 127⟩, ⟨948986, 1072346, 0⟩, ⟨1072346, 1079066, 128⟩, ⟨1079066, 1198986, 127⟩, ⟨1198986, 1322346, 0⟩, ⟨1322346, 1329066, 128⟩, ⟨1329066, 1448986, 127⟩, ⟨1448986, 1572346, 0⟩, ⟨1572346, 1579066, 128⟩, ⟨1579066, 1698986, 127⟩, ⟨1698986, 1822346, 0⟩, ⟨1822346, 1829066, 128⟩, ⟨1829066, 1948986, 127⟩, ⟨1948986, 2000000, 0⟩] },
  -- L4-SW-5-p0
  { src := 144, dst := 148, base := 0, entries := [⟨0, 50362, 127⟩, ⟨50362, 62698, 0⟩, ⟨62698, 63882, 128⟩, ⟨63882, 71674, 0⟩, ⟨71674, 73882, 128⟩, ⟨73882, 1050362, 127⟩, ⟨1050362, 1062698, 0⟩, ⟨1062698, 1063882, 128⟩, ⟨1063882, 1071674, 0⟩, ⟨1071674, 1073882, 128⟩, ⟨1073882, 2000000, 127⟩] }
]
def ports23 : List AutoTSN.Port := [
  -- L4-SW-6-p3
  { src := 148, dst := 149, base := 0, entries := [⟨0, 16153, 0⟩, ⟨16153, 22873, 128⟩, ⟨22873, 392793, 127⟩, ⟨392793, 516153, 0⟩, ⟨516153, 522873, 128⟩, ⟨522873, 892793, 127⟩, ⟨892793, 1016153, 0⟩, ⟨1016153, 1022873, 128⟩, ⟨1022873, 1392793, 127⟩, ⟨1392793, 1516153, 0⟩, ⟨1516153, 1522873, 128⟩, ⟨1522873, 1892793, 127⟩, ⟨1892793, 2000000, 0⟩] },
  -- L4-SW-6-p1
  { src := 148, dst := 152, base := 0, entries := [⟨0, 21153, 0⟩, ⟨21153, 27873, 128⟩, ⟨27873, 397793, 127⟩, ⟨397793, 521153, 0⟩, ⟨521153, 527873, 128⟩, ⟨527873, 897793, 127⟩, ⟨897793, 1021153, 0⟩, ⟨1021153, 1027873, 128⟩, ⟨1027873, 1397793, 127⟩, ⟨1397793, 1521153, 0⟩, ⟨1521153, 1527873, 128⟩, ⟨1527873, 1897793, 127⟩, ⟨1897793, 2000000, 0⟩] },
  -- L4-SW-6-p4
  { src := 148, dst := 144, base := 0, entries := [⟨0, 28425, 127⟩, ⟨28425, 40761, 0⟩, ⟨40761, 42969, 128⟩, ⟨42969, 1028425, 127⟩, ⟨1028425, 1040761, 0⟩, ⟨1040761, 1042969, 128⟩, ⟨1042969, 2000000, 127⟩] },
  -- L4-SW-6-p0
  { src := 148, dst := 153, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 20760, 0⟩, ⟨20760, 32920, 128⟩, ⟨32920, 54696, 127⟩, ⟨54696, 67032, 0⟩, ⟨67032, 68216, 128⟩, ⟨68216, 72032, 0⟩, ⟨72032, 73216, 128⟩, ⟨73216, 77032, 0⟩, ⟨77032, 79240, 128⟩, ⟨79240, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 515760, 0⟩, ⟨515760, 516432, 128⟩, ⟨516432, 520760, 0⟩, ⟨520760, 532920, 128⟩, ⟨532920, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1020760, 0⟩, ⟨1020760, 1032920, 128⟩, ⟨1032920, 1054696, 127⟩, ⟨1054696, 1067032, 0⟩, ⟨1067032, 1068216, 128⟩, ⟨1068216, 1072032, 0⟩, ⟨1072032, 1073216, 128⟩, ⟨1073216, 1077032, 0⟩, ⟨1077032, 1079240, 128⟩, ⟨1079240, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1515760, 0⟩, ⟨1515760, 1516432, 128⟩, ⟨1516432, 1520760, 0⟩, ⟨1520760, 1532920, 128⟩, ⟨1532920, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L4-SW-7-p4
  { src := 153, dst := 148, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 13003, 128⟩, ⟨13003, 17331, 0⟩, ⟨17331, 18003, 128⟩, ⟨18003, 23067, 127⟩, ⟨23067, 35403, 0⟩, ⟨35403, 37611, 128⟩, ⟨37611, 499995, 127⟩, ⟨499995, 512331, 0⟩, ⟨512331, 513003, 128⟩, ⟨513003, 517331, 0⟩, ⟨517331, 518003, 128⟩, ⟨518003, 999995, 127⟩, ⟨999995, 1012331, 0⟩, ⟨1012331, 1013003, 128⟩, ⟨1013003, 1017331, 0⟩, ⟨1017331, 1018003, 128⟩, ⟨1018003, 1023067, 127⟩, ⟨1023067, 1035403, 0⟩, ⟨1035403, 1037611, 128⟩, ⟨1037611, 1499995, 127⟩, ⟨1499995, 1512331, 0⟩, ⟨1512331, 1513003, 128⟩, ⟨1513003, 1517331, 0⟩, ⟨1517331, 1518003, 128⟩, ⟨1518003, 1999995, 127⟩, ⟨1999995, 2000000, 0⟩] },
  -- L4-SW-7-p0
  { src := 153, dst := 157, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 23734, 127⟩, ⟨23734, 36070, 0⟩, ⟨36070, 60390, 128⟩, ⟨60390, 71366, 0⟩, ⟨71366, 72550, 128⟩, ⟨72550, 76366, 0⟩, ⟨76366, 77550, 128⟩, ⟨77550, 82390, 0⟩, ⟨82390, 84598, 128⟩, ⟨84598, 89438, 0⟩, ⟨89438, 90622, 128⟩, ⟨90622, 95054, 127⟩, ⟨95054, 107390, 0⟩, ⟨107390, 109598, 128⟩, ⟨109598, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 519582, 0⟩, ⟨519582, 520254, 128⟩, ⟨520254, 523734, 127⟩, ⟨523734, 536070, 0⟩, ⟨536070, 560390, 128⟩, ⟨560390, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1023734, 127⟩, ⟨1023734, 1036070, 0⟩, ⟨1036070, 1060390, 128⟩, ⟨1060390, 1071366, 0⟩, ⟨1071366, 1072550, 128⟩, ⟨1072550, 1076366, 0⟩, ⟨1076366, 1077550, 128⟩, ⟨1077550, 1082390, 0⟩, ⟨1082390, 1084598, 128⟩, ⟨1084598, 1089438, 0⟩, ⟨1089438, 1090622, 128⟩, ⟨1090622, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1519582, 0⟩, ⟨1519582, 1520254, 128⟩, ⟨1520254, 1523734, 127⟩, ⟨1523734, 1536070, 0⟩, ⟨1536070, 1560390, 128⟩, ⟨1560390, 2000000, 127⟩] },
  -- L4-SW-8-p3
  { src := 157, dst := 158, base := 0, entries := [⟨0, 33509, 0⟩, ⟨33509, 40229, 128⟩, ⟨40229, 910149, 127⟩, ⟨910149, 1033509, 0⟩, ⟨1033509, 1040229, 128⟩, ⟨1040229, 1910149, 127⟩, ⟨1910149, 2000000, 0⟩] },
  -- L4-SW-8-p1
  { src := 157, dst := 160, base := 0, entries := [⟨0, 23437, 0⟩, ⟨23437, 30157, 128⟩, ⟨30157, 900077, 127⟩, ⟨900077, 1023437, 0⟩, ⟨1023437, 1030157, 128⟩, ⟨1030157, 1900077, 127⟩, ⟨1900077, 2000000, 0⟩] }
]
def ports24 : List AutoTSN.Port := [
  -- L4-SW-8-p0
  { src := 157, dst := 122, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 29076, 128⟩, ⟨29076, 39044, 127⟩, ⟨39044, 51380, 0⟩, ⟨51380, 76884, 128⟩, ⟨76884, 80700, 0⟩, ⟨80700, 81884, 128⟩, ⟨81884, 87748, 0⟩, ⟨87748, 89956, 128⟩, ⟨89956, 93772, 0⟩, ⟨93772, 94956, 128⟩, ⟨94956, 98772, 0⟩, ⟨98772, 99956, 128⟩, ⟨99956, 100412, 127⟩, ⟨100412, 112748, 0⟩, ⟨112748, 114956, 128⟩, ⟨114956, 506068, 127⟩, ⟨506068, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 523404, 0⟩, ⟨523404, 524076, 128⟩, ⟨524076, 539044, 127⟩, ⟨539044, 551380, 0⟩, ⟨551380, 576372, 128⟩, ⟨576372, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1029076, 128⟩, ⟨1029076, 1039044, 127⟩, ⟨1039044, 1051380, 0⟩, ⟨1051380, 1076884, 128⟩, ⟨1076884, 1080700, 0⟩, ⟨1080700, 1081884, 128⟩, ⟨1081884, 1087748, 0⟩, ⟨1087748, 1089956, 128⟩, ⟨1089956, 1093772, 0⟩, ⟨1093772, 1094956, 128⟩, ⟨1094956, 1098772, 0⟩, ⟨1098772, 1099956, 128⟩, ⟨1099956, 1506068, 127⟩, ⟨1506068, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1523404, 0⟩, ⟨1523404, 1524076, 128⟩, ⟨1524076, 1539044, 127⟩, ⟨1539044, 1551380, 0⟩, ⟨1551380, 1576372, 128⟩, ⟨1576372, 2000000, 127⟩] },
  -- L4-SW-8-p4
  { src := 157, dst := 153, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 17709, 127⟩, ⟨17709, 30045, 0⟩, ⟨30045, 32253, 128⟩, ⟨32253, 496173, 127⟩, ⟨496173, 508509, 0⟩, ⟨508509, 509181, 128⟩, ⟨509181, 513509, 0⟩, ⟨513509, 514181, 128⟩, ⟨514181, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1017709, 127⟩, ⟨1017709, 1030045, 0⟩, ⟨1030045, 1032253, 128⟩, ⟨1032253, 1496173, 127⟩, ⟨1496173, 1508509, 0⟩, ⟨1508509, 1509181, 128⟩, ⟨1509181, 1513509, 0⟩, ⟨1513509, 1514181, 128⟩, ⟨1514181, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L4-TST-7-p0
  { src := 155, dst := 153, base := 0, entries := [⟨0, 89821, 127⟩, ⟨89821, 102157, 0⟩, ⟨102157, 104365, 128⟩, ⟨104365, 2000000, 127⟩] },
  -- L5-CAM-2-p1
  { src := 171, dst := 170, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L5-CAM-3-p0
  { src := 177, dst := 175, base := 0, entries := [⟨0, 22375, 127⟩, ⟨22375, 34711, 0⟩, ⟨34711, 46871, 128⟩, ⟨46871, 522375, 127⟩, ⟨522375, 534711, 0⟩, ⟨534711, 546871, 128⟩, ⟨546871, 1022375, 127⟩, ⟨1022375, 1034711, 0⟩, ⟨1034711, 1046871, 128⟩, ⟨1046871, 1522375, 127⟩, ⟨1522375, 1534711, 0⟩, ⟨1534711, 1546871, 128⟩, ⟨1546871, 2000000, 127⟩] },
  -- L5-CAM-4-p1
  { src := 181, dst := 180, base := 0, entries := [⟨0, 7241, 0⟩, ⟨7241, 19401, 128⟩, ⟨19401, 494905, 127⟩, ⟨494905, 507241, 0⟩, ⟨507241, 519401, 128⟩, ⟨519401, 994905, 127⟩, ⟨994905, 1007241, 0⟩, ⟨1007241, 1019401, 128⟩, ⟨1019401, 1494905, 127⟩, ⟨1494905, 1507241, 0⟩, ⟨1507241, 1519401, 128⟩, ⟨1519401, 1994905, 127⟩, ⟨1994905, 2000000, 0⟩] },
  -- L5-CAM-5-p0
  { src := 185, dst := 184, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L5-CAM-7-p0
  { src := 195, dst := 194, base := 0, entries := [⟨0, 49845, 127⟩, ⟨49845, 62181, 0⟩, ⟨62181, 74341, 128⟩, ⟨74341, 549845, 127⟩, ⟨549845, 562181, 0⟩, ⟨562181, 574341, 128⟩, ⟨574341, 1049845, 127⟩, ⟨1049845, 1062181, 0⟩, ⟨1062181, 1074341, 128⟩, ⟨1074341, 1549845, 127⟩, ⟨1549845, 1562181, 0⟩, ⟨1562181, 1574341, 128⟩, ⟨1574341, 2000000, 127⟩] },
  -- L5-DRV-1A-p1
  { src := 167, dst := 166, base := 0, entries := [⟨0, 459556, 127⟩, ⟨459556, 582916, 0⟩, ⟨582916, 589636, 128⟩, ⟨589636, 1459556, 127⟩, ⟨1459556, 1582916, 0⟩, ⟨1582916, 1589636, 128⟩, ⟨1589636, 2000000, 127⟩] },
  -- L5-DRV-1B-p1
  { src := 169, dst := 166, base := 0, entries := [⟨0, 18644, 0⟩, ⟨18644, 25364, 128⟩, ⟨25364, 895284, 127⟩, ⟨895284, 1018644, 0⟩, ⟨1018644, 1025364, 128⟩, ⟨1025364, 1895284, 127⟩, ⟨1895284, 2000000, 0⟩] },
  -- L5-DRV-3A-p1
  { src := 176, dst := 175, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L5-DRV-3B-p1
  { src := 179, dst := 175, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 382640, 127⟩, ⟨382640, 506000, 0⟩, ⟨506000, 512720, 128⟩, ⟨512720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1382640, 127⟩, ⟨1382640, 1506000, 0⟩, ⟨1506000, 1512720, 128⟩, ⟨1512720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L5-DRV-8A-p0
  { src := 199, dst := 198, base := 0, entries := [⟨0, 471716, 127⟩, ⟨471716, 595076, 0⟩, ⟨595076, 601796, 128⟩, ⟨601796, 1471716, 127⟩, ⟨1471716, 1595076, 0⟩, ⟨1595076, 1601796, 128⟩, ⟨1601796, 2000000, 127⟩] }
]
def ports25 : List AutoTSN.Port := [
  -- L5-DRV-8B-p0
  { src := 201, dst := 198, base := 0, entries := [⟨0, 28644, 0⟩, ⟨28644, 35364, 128⟩, ⟨35364, 905284, 127⟩, ⟨905284, 1028644, 0⟩, ⟨1028644, 1035364, 128⟩, ⟨1035364, 1905284, 127⟩, ⟨1905284, 2000000, 0⟩] },
  -- L5-EDGE-p0
  { src := 165, dst := 161, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 3208, 128⟩, ⟨3208, 15116, 0⟩, ⟨15116, 23276, 128⟩, ⟨23276, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L5-HMI-p1
  { src := 164, dst := 161, base := 0, entries := [⟨0, 111464, 127⟩, ⟨111464, 123800, 0⟩, ⟨123800, 124984, 128⟩, ⟨124984, 2000000, 127⟩] },
  -- L5-IO-1-p1
  { src := 168, dst := 166, base := 0, entries := [⟨0, 92796, 0⟩, ⟨92796, 104636, 128⟩, ⟨104636, 969436, 127⟩, ⟨969436, 1092796, 0⟩, ⟨1092796, 1104636, 128⟩, ⟨1104636, 1969436, 127⟩, ⟨1969436, 2000000, 0⟩] },
  -- L5-IO-2-p1
  { src := 173, dst := 170, base := 0, entries := [⟨0, 83462, 0⟩, ⟨83462, 95302, 128⟩, ⟨95302, 960102, 127⟩, ⟨960102, 1083462, 0⟩, ⟨1083462, 1095302, 128⟩, ⟨1095302, 1960102, 127⟩, ⟨1960102, 2000000, 0⟩] },
  -- L5-IO-3-p0
  { src := 178, dst := 175, base := 0, entries := [⟨0, 74128, 0⟩, ⟨74128, 85968, 128⟩, ⟨85968, 950768, 127⟩, ⟨950768, 1074128, 0⟩, ⟨1074128, 1085968, 128⟩, ⟨1085968, 1950768, 127⟩, ⟨1950768, 2000000, 0⟩] },
  -- L5-IO-4-p1
  { src := 183, dst := 180, base := 0, entries := [⟨0, 64794, 0⟩, ⟨64794, 76634, 128⟩, ⟨76634, 941434, 127⟩, ⟨941434, 1064794, 0⟩, ⟨1064794, 1076634, 128⟩, ⟨1076634, 1941434, 127⟩, ⟨1941434, 2000000, 0⟩] },
  -- L5-IO-5-p0
  { src := 187, dst := 184, base := 0, entries := [⟨0, 31546, 0⟩, ⟨31546, 43386, 128⟩, ⟨43386, 908186, 127⟩, ⟨908186, 1031546, 0⟩, ⟨1031546, 1043386, 128⟩, ⟨1043386, 1908186, 127⟩, ⟨1908186, 2000000, 0⟩] },
  -- L5-IO-6-p0
  { src := 192, dst := 189, base := 0, entries := [⟨0, 40880, 0⟩, ⟨40880, 52720, 128⟩, ⟨52720, 917520, 127⟩, ⟨917520, 1040880, 0⟩, ⟨1040880, 1052720, 128⟩, ⟨1052720, 1917520, 127⟩, ⟨1917520, 2000000, 0⟩] },
  -- L5-IO-7-p0
  { src := 197, dst := 194, base := 0, entries := [⟨0, 50214, 0⟩, ⟨50214, 62054, 128⟩, ⟨62054, 926854, 127⟩, ⟨926854, 1050214, 0⟩, ⟨1050214, 1062054, 128⟩, ⟨1062054, 1926854, 127⟩, ⟨1926854, 2000000, 0⟩] },
  -- L5-IO-8-p0
  { src := 200, dst := 198, base := 0, entries := [⟨0, 59548, 0⟩, ⟨59548, 71388, 128⟩, ⟨71388, 936188, 127⟩, ⟨936188, 1059548, 0⟩, ⟨1059548, 1071388, 128⟩, ⟨1071388, 1936188, 127⟩, ⟨1936188, 2000000, 0⟩] },
  -- L5-LC-2-p1
  { src := 174, dst := 170, base := 0, entries := [⟨0, 33102, 0⟩, ⟨33102, 39822, 128⟩, ⟨39822, 909742, 127⟩, ⟨909742, 1033102, 0⟩, ⟨1033102, 1039822, 128⟩, ⟨1039822, 1909742, 127⟩, ⟨1909742, 2000000, 0⟩] },
  -- L5-LC-5-p0
  { src := 188, dst := 184, base := 0, entries := [⟨0, 83610, 0⟩, ⟨83610, 90330, 128⟩, ⟨90330, 960250, 127⟩, ⟨960250, 1083610, 0⟩, ⟨1083610, 1090330, 128⟩, ⟨1090330, 1960250, 127⟩, ⟨1960250, 2000000, 0⟩] },
  -- L5-PLC-p2
  { src := 162, dst := 161, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 11000, 0⟩, ⟨11000, 13880, 128⟩, ⟨13880, 16000, 0⟩, ⟨16000, 18880, 128⟩, ⟨18880, 19464, 0⟩, ⟨19464, 29832, 128⟩, ⟨29832, 54170, 127⟩, ⟨54170, 66506, 0⟩, ⟨66506, 72970, 128⟩, ⟨72970, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 505928, 128⟩, ⟨505928, 506000, 0⟩, ⟨506000, 506672, 128⟩, ⟨506672, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1011000, 0⟩, ⟨1011000, 1013880, 128⟩, ⟨1013880, 1016000, 0⟩, ⟨1016000, 1018880, 128⟩, ⟨1018880, 1019464, 0⟩, ⟨1019464, 1021672, 128⟩, ⟨1021672, 1058426, 127⟩, ⟨1058426, 1070762, 0⟩, ⟨1070762, 1072970, 128⟩, ⟨1072970, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1501672, 128⟩, ⟨1501672, 1506000, 0⟩, ⟨1506000, 1506672, 128⟩, ⟨1506672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L5-RC-2-p0
  { src := 172, dst := 170, base := 0, entries := [⟨0, 30477, 127⟩, ⟨30477, 42813, 0⟩, ⟨42813, 45021, 128⟩, ⟨45021, 1030477, 127⟩, ⟨1030477, 1042813, 0⟩, ⟨1042813, 1045021, 128⟩, ⟨1045021, 2000000, 127⟩] },
  -- L5-RC-5-p0
  { src := 186, dst := 184, base := 0, entries := [⟨0, 9761, 127⟩, ⟨9761, 22097, 0⟩, ⟨22097, 24305, 128⟩, ⟨24305, 1009761, 127⟩, ⟨1009761, 1022097, 0⟩, ⟨1022097, 1024305, 128⟩, ⟨1024305, 2000000, 127⟩] },
  -- L5-RC-6-p0
  { src := 190, dst := 189, base := 0, entries := [⟨0, 20119, 127⟩, ⟨20119, 32455, 0⟩, ⟨32455, 35847, 128⟩, ⟨35847, 1020119, 127⟩, ⟨1020119, 1032455, 0⟩, ⟨1032455, 1035847, 128⟩, ⟨1035847, 2000000, 127⟩] },
  -- L5-SIO-6-p0
  { src := 193, dst := 189, base := 0, entries := [⟨0, 36000, 0⟩, ⟨36000, 42720, 128⟩, ⟨42720, 912640, 127⟩, ⟨912640, 1036000, 0⟩, ⟨1036000, 1042720, 128⟩, ⟨1042720, 1912640, 127⟩, ⟨1912640, 2000000, 0⟩] },
  -- L5-SPLC-p0
  { src := 163, dst := 161, base := 0, entries := [⟨0, 20232, 0⟩, ⟨20232, 33672, 128⟩, ⟨33672, 896872, 127⟩, ⟨896872, 1020232, 0⟩, ⟨1020232, 1033672, 128⟩, ⟨1033672, 1896872, 127⟩, ⟨1896872, 2000000, 0⟩] },
  -- L5-SW-0-p5
  { src := 161, dst := 327, base := 0, entries := [⟨0, 25057, 127⟩, ⟨25057, 26291, 0⟩, ⟨26291, 27107, 128⟩, ⟨27107, 74751, 127⟩, ⟨74751, 75985, 0⟩, ⟨75985, 76206, 128⟩, ⟨76206, 507709, 127⟩, ⟨507709, 508943, 0⟩, ⟨508943, 509369, 128⟩, ⟨509369, 1074751, 127⟩, ⟨1074751, 1075985, 0⟩, ⟨1075985, 1076206, 128⟩, ⟨1076206, 2000000, 127⟩] }
]
def ports26 : List AutoTSN.Port := [
  -- L5-SW-0-p6
  { src := 161, dst := 165, base := 0, entries := [⟨0, 61441, 127⟩, ⟨61441, 73777, 0⟩, ⟨73777, 78033, 128⟩, ⟨78033, 83666, 0⟩, ⟨83666, 120146, 128⟩, ⟨120146, 132130, 0⟩, ⟨132130, 136386, 128⟩, ⟨136386, 571330, 127⟩, ⟨571330, 583666, 0⟩, ⟨583666, 620146, 128⟩, ⟨620146, 1071330, 127⟩, ⟨1071330, 1083666, 0⟩, ⟨1083666, 1120146, 128⟩, ⟨1120146, 1571330, 127⟩, ⟨1571330, 1583666, 0⟩, ⟨1583666, 1620146, 128⟩, ⟨1620146, 2000000, 127⟩] },
  -- L5-SW-0-p4
  { src := 161, dst := 164, base := 0, entries := [⟨0, 20511, 127⟩, ⟨20511, 32847, 0⟩, ⟨32847, 41007, 128⟩, ⟨41007, 2000000, 127⟩] },
  -- L5-SW-0-p1
  { src := 161, dst := 162, base := 0, entries := [⟨0, 6223, 0⟩, ⟨6223, 8431, 128⟩, ⟨8431, 14905, 0⟩, ⟨14905, 17113, 128⟩, ⟨17113, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 42226, 0⟩, ⟨42226, 42898, 128⟩, ⟨42898, 48762, 0⟩, ⟨48762, 50970, 128⟩, ⟨50970, 53762, 0⟩, ⟨53762, 55970, 128⟩, ⟨55970, 58762, 0⟩, ⟨58762, 60970, 128⟩, ⟨60970, 63762, 0⟩, ⟨63762, 64946, 128⟩, ⟨64946, 68762, 0⟩, ⟨68762, 69946, 128⟩, ⟨69946, 73762, 0⟩, ⟨73762, 74946, 128⟩, ⟨74946, 78762, 0⟩, ⟨78762, 79946, 128⟩, ⟨79946, 83762, 0⟩, ⟨83762, 85970, 128⟩, ⟨85970, 97010, 0⟩, ⟨97010, 98194, 128⟩, ⟨98194, 102010, 0⟩, ⟨102010, 103194, 128⟩, ⟨103194, 107010, 0⟩, ⟨107010, 108194, 128⟩, ⟨108194, 112010, 0⟩, ⟨112010, 113194, 128⟩, ⟨113194, 118034, 0⟩, ⟨118034, 120242, 128⟩, ⟨120242, 123034, 0⟩, ⟨123034, 125242, 128⟩, ⟨125242, 128034, 0⟩, ⟨128034, 129218, 128⟩, ⟨129218, 509890, 127⟩, ⟨509890, 522226, 0⟩, ⟨522226, 522898, 128⟩, ⟨522898, 527226, 0⟩, ⟨527226, 527898, 128⟩, ⟨527898, 584162, 127⟩, ⟨584162, 596498, 0⟩, ⟨596498, 597170, 128⟩, ⟨597170, 608658, 0⟩, ⟨608658, 609330, 128⟩, ⟨609330, 1009890, 127⟩, ⟨1009890, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1042226, 0⟩, ⟨1042226, 1042898, 128⟩, ⟨1042898, 1048762, 0⟩, ⟨1048762, 1050970, 128⟩, ⟨1050970, 1053762, 0⟩, ⟨1053762, 1055970, 128⟩, ⟨1055970, 1058762, 0⟩, ⟨1058762, 1060970, 128⟩, ⟨1060970, 1063762, 0⟩, ⟨1063762, 1064946, 128⟩, ⟨1064946, 1068762, 0⟩, ⟨1068762, 1069946, 128⟩, ⟨1069946, 1073762, 0⟩, ⟨1073762, 1074946, 128⟩, ⟨1074946, 1078762, 0⟩, ⟨1078762, 1079946, 128⟩, ⟨1079946, 1083762, 0⟩, ⟨1083762, 1085970, 128⟩, ⟨1085970, 1097010, 0⟩, ⟨1097010, 1098194, 128⟩, ⟨1098194, 1102010, 0⟩, ⟨1102010, 1103194, 128⟩, ⟨1103194, 1107010, 0⟩, ⟨1107010, 1108194, 128⟩, ⟨1108194, 1112010, 0⟩, ⟨1112010, 1113194, 128⟩, ⟨1113194, 1509890, 127⟩, ⟨1509890, 1522226, 0⟩, ⟨1522226, 1522898, 128⟩, ⟨1522898, 1527226, 0⟩, ⟨1527226, 1527898, 128⟩, ⟨1527898, 1584162, 127⟩, ⟨1584162, 1596498, 0⟩, ⟨1596498, 1597170, 128⟩, ⟨1597170, 1608658, 0⟩, ⟨1608658, 1609330, 128⟩, ⟨1609330, 1993887, 127⟩, ⟨1993887, 2000000, 0⟩] },
  -- L5-SW-0-p9
  { src := 161, dst := 163, base := 0, entries := [⟨0, 50506, 0⟩, ⟨50506, 63946, 128⟩, ⟨63946, 108658, 0⟩, ⟨108658, 115378, 128⟩, ⟨115378, 927146, 127⟩, ⟨927146, 1050506, 0⟩, ⟨1050506, 1063946, 128⟩, ⟨1063946, 1108658, 0⟩, ⟨1108658, 1115378, 128⟩, ⟨1115378, 1927146, 127⟩, ⟨1927146, 2000000, 0⟩] },
  -- L5-SW-0-p3
  { src := 161, dst := 166, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 14687, 0⟩, ⟨14687, 15359, 128⟩, ⟨15359, 19687, 0⟩, ⟨19687, 20359, 128⟩, ⟨20359, 24687, 0⟩, ⟨24687, 26895, 128⟩, ⟨26895, 36687, 0⟩, ⟨36687, 37359, 128⟩, ⟨37359, 492351, 127⟩, ⟨492351, 504687, 0⟩, ⟨504687, 505359, 128⟩, ⟨505359, 509687, 0⟩, ⟨509687, 510359, 128⟩, ⟨510359, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1014687, 0⟩, ⟨1014687, 1015359, 128⟩, ⟨1015359, 1019687, 0⟩, ⟨1019687, 1020359, 128⟩, ⟨1020359, 1024687, 0⟩, ⟨1024687, 1026895, 128⟩, ⟨1026895, 1036687, 0⟩, ⟨1036687, 1037359, 128⟩, ⟨1037359, 1492351, 127⟩, ⟨1492351, 1504687, 0⟩, ⟨1504687, 1505359, 128⟩, ⟨1505359, 1509687, 0⟩, ⟨1509687, 1510359, 128⟩, ⟨1510359, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L5-SW-0-p11
  { src := 161, dst := 198, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 16895, 0⟩, ⟨16895, 19103, 128⟩, ⟨19103, 21895, 0⟩, ⟨21895, 24103, 128⟩, ⟨24103, 29967, 0⟩, ⟨29967, 30639, 128⟩, ⟨30639, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1016895, 0⟩, ⟨1016895, 1019103, 128⟩, ⟨1019103, 1021895, 0⟩, ⟨1021895, 1024103, 128⟩, ⟨1024103, 1029967, 0⟩, ⟨1029967, 1030639, 128⟩, ⟨1030639, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] }
]
def ports27 : List AutoTSN.Port := [
  -- L5-SW-1-p1
  { src := 166, dst := 167, base := 0, entries := [⟨0, 18509, 0⟩, ⟨18509, 25229, 128⟩, ⟨25229, 895149, 127⟩, ⟨895149, 1018509, 0⟩, ⟨1018509, 1025229, 128⟩, ⟨1025229, 1895149, 127⟩, ⟨1895149, 2000000, 0⟩] },
  -- L5-SW-1-p3
  { src := 166, dst := 169, base := 0, entries := [⟨0, 23509, 0⟩, ⟨23509, 30229, 128⟩, ⟨30229, 900149, 127⟩, ⟨900149, 1023509, 0⟩, ⟨1023509, 1030229, 128⟩, ⟨1030229, 1900149, 127⟩, ⟨1900149, 2000000, 0⟩] },
  -- L5-SW-1-p6
  { src := 166, dst := 161, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 29076, 128⟩, ⟨29076, 34348, 127⟩, ⟨34348, 46684, 0⟩, ⟨46684, 47356, 128⟩, ⟨47356, 53404, 0⟩, ⟨53404, 55612, 128⟩, ⟨55612, 56020, 127⟩, ⟨56020, 68356, 0⟩, ⟨68356, 93860, 128⟩, ⟨93860, 97676, 0⟩, ⟨97676, 98860, 128⟩, ⟨98860, 102676, 0⟩, ⟨102676, 103860, 128⟩, ⟨103860, 107676, 0⟩, ⟨107676, 108860, 128⟩, ⟨108860, 112676, 0⟩, ⟨112676, 114884, 128⟩, ⟨114884, 506068, 127⟩, ⟨506068, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 523404, 0⟩, ⟨523404, 524076, 128⟩, ⟨524076, 556020, 127⟩, ⟨556020, 568356, 0⟩, ⟨568356, 593348, 128⟩, ⟨593348, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1029076, 128⟩, ⟨1029076, 1034348, 127⟩, ⟨1034348, 1046684, 0⟩, ⟨1046684, 1047356, 128⟩, ⟨1047356, 1053404, 0⟩, ⟨1053404, 1055612, 128⟩, ⟨1055612, 1056020, 127⟩, ⟨1056020, 1068356, 0⟩, ⟨1068356, 1093860, 128⟩, ⟨1093860, 1097676, 0⟩, ⟨1097676, 1098860, 128⟩, ⟨1098860, 1102676, 0⟩, ⟨1102676, 1103860, 128⟩, ⟨1103860, 1107676, 0⟩, ⟨1107676, 1108860, 128⟩, ⟨1108860, 1506068, 127⟩, ⟨1506068, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1523404, 0⟩, ⟨1523404, 1524076, 128⟩, ⟨1524076, 1556020, 127⟩, ⟨1556020, 1568356, 0⟩, ⟨1568356, 1593348, 128⟩, ⟨1593348, 2000000, 127⟩] },
  -- L5-SW-1-p7
  { src := 166, dst := 170, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 17709, 127⟩, ⟨17709, 30045, 0⟩, ⟨30045, 32253, 128⟩, ⟨32253, 40509, 0⟩, ⟨40509, 41181, 128⟩, ⟨41181, 496173, 127⟩, ⟨496173, 508509, 0⟩, ⟨508509, 509181, 128⟩, ⟨509181, 513509, 0⟩, ⟨513509, 514181, 128⟩, ⟨514181, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1017709, 127⟩, ⟨1017709, 1030045, 0⟩, ⟨1030045, 1032253, 128⟩, ⟨1032253, 1040509, 0⟩, ⟨1040509, 1041181, 128⟩, ⟨1041181, 1496173, 127⟩, ⟨1496173, 1508509, 0⟩, ⟨1508509, 1509181, 128⟩, ⟨1509181, 1513509, 0⟩, ⟨1513509, 1514181, 128⟩, ⟨1514181, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L5-SW-2-p4
  { src := 170, dst := 172, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 23067, 127⟩, ⟨23067, 35403, 0⟩, ⟨35403, 37611, 128⟩, ⟨37611, 44331, 0⟩, ⟨44331, 45003, 128⟩, ⟨45003, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1023067, 127⟩, ⟨1023067, 1035403, 0⟩, ⟨1035403, 1037611, 128⟩, ⟨1037611, 1044331, 0⟩, ⟨1044331, 1045003, 128⟩, ⟨1045003, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L5-SW-2-p5
  { src := 170, dst := 166, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 30526, 127⟩, ⟨30526, 42862, 0⟩, ⟨42862, 43534, 128⟩, ⟨43534, 48046, 0⟩, ⟨48046, 50254, 128⟩, ⟨50254, 53046, 0⟩, ⟨53046, 77366, 128⟩, ⟨77366, 88342, 0⟩, ⟨88342, 89526, 128⟩, ⟨89526, 93342, 0⟩, ⟨93342, 94526, 128⟩, ⟨94526, 98342, 0⟩, ⟨98342, 99526, 128⟩, ⟨99526, 107318, 0⟩, ⟨107318, 109526, 128⟩, ⟨109526, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 519582, 0⟩, ⟨519582, 520254, 128⟩, ⟨520254, 540710, 127⟩, ⟨540710, 553046, 0⟩, ⟨553046, 577366, 128⟩, ⟨577366, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1030526, 127⟩, ⟨1030526, 1042862, 0⟩, ⟨1042862, 1043534, 128⟩, ⟨1043534, 1048046, 0⟩, ⟨1048046, 1050254, 128⟩, ⟨1050254, 1053046, 0⟩, ⟨1053046, 1077366, 128⟩, ⟨1077366, 1088342, 0⟩, ⟨1088342, 1089526, 128⟩, ⟨1089526, 1093342, 0⟩, ⟨1093342, 1094526, 128⟩, ⟨1094526, 1098342, 0⟩, ⟨1098342, 1099526, 128⟩, ⟨1099526, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1519582, 0⟩, ⟨1519582, 1520254, 128⟩, ⟨1520254, 1540710, 127⟩, ⟨1540710, 1553046, 0⟩, ⟨1553046, 1577366, 128⟩, ⟨1577366, 2000000, 127⟩] }
]
def ports28 : List AutoTSN.Port := [
  -- L5-SW-2-p7
  { src := 170, dst := 175, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 13003, 128⟩, ⟨13003, 17331, 0⟩, ⟨17331, 18003, 128⟩, ⟨18003, 499995, 127⟩, ⟨499995, 512331, 0⟩, ⟨512331, 513003, 128⟩, ⟨513003, 517331, 0⟩, ⟨517331, 518003, 128⟩, ⟨518003, 999995, 127⟩, ⟨999995, 1012331, 0⟩, ⟨1012331, 1013003, 128⟩, ⟨1013003, 1017331, 0⟩, ⟨1017331, 1018003, 128⟩, ⟨1018003, 1499995, 127⟩, ⟨1499995, 1512331, 0⟩, ⟨1512331, 1513003, 128⟩, ⟨1513003, 1517331, 0⟩, ⟨1517331, 1518003, 128⟩, ⟨1518003, 1999995, 127⟩, ⟨1999995, 2000000, 0⟩] },
  -- L5-SW-3-p1
  { src := 175, dst := 176, base := 0, entries := [⟨0, 16153, 0⟩, ⟨16153, 22873, 128⟩, ⟨22873, 392793, 127⟩, ⟨392793, 516153, 0⟩, ⟨516153, 522873, 128⟩, ⟨522873, 892793, 127⟩, ⟨892793, 1016153, 0⟩, ⟨1016153, 1022873, 128⟩, ⟨1022873, 1392793, 127⟩, ⟨1392793, 1516153, 0⟩, ⟨1516153, 1522873, 128⟩, ⟨1522873, 1892793, 127⟩, ⟨1892793, 2000000, 0⟩] },
  -- L5-SW-3-p3
  { src := 175, dst := 179, base := 0, entries := [⟨0, 21153, 0⟩, ⟨21153, 27873, 128⟩, ⟨27873, 397793, 127⟩, ⟨397793, 521153, 0⟩, ⟨521153, 527873, 128⟩, ⟨527873, 897793, 127⟩, ⟨897793, 1021153, 0⟩, ⟨1021153, 1027873, 128⟩, ⟨1027873, 1397793, 127⟩, ⟨1397793, 1521153, 0⟩, ⟨1521153, 1527873, 128⟩, ⟨1527873, 1897793, 127⟩, ⟨1897793, 2000000, 0⟩] },
  -- L5-SW-3-p5
  { src := 175, dst := 170, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 25400, 127⟩, ⟨25400, 37736, 0⟩, ⟨37736, 62056, 128⟩, ⟨62056, 71672, 127⟩, ⟨71672, 84008, 0⟩, ⟨84008, 85192, 128⟩, ⟨85192, 89008, 0⟩, ⟨89008, 90192, 128⟩, ⟨90192, 101960, 0⟩, ⟨101960, 104168, 128⟩, ⟨104168, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 515760, 0⟩, ⟨515760, 516432, 128⟩, ⟨516432, 525400, 127⟩, ⟨525400, 537736, 0⟩, ⟨537736, 562056, 128⟩, ⟨562056, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1025400, 127⟩, ⟨1025400, 1037736, 0⟩, ⟨1037736, 1062056, 128⟩, ⟨1062056, 1071672, 127⟩, ⟨1071672, 1084008, 0⟩, ⟨1084008, 1085192, 128⟩, ⟨1085192, 1089008, 0⟩, ⟨1089008, 1090192, 128⟩, ⟨1090192, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1515760, 0⟩, ⟨1515760, 1516432, 128⟩, ⟨1516432, 1525400, 127⟩, ⟨1525400, 1537736, 0⟩, ⟨1537736, 1562056, 128⟩, ⟨1562056, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L5-SW-4-p5
  { src := 180, dst := 175, base := 0, entries := [⟨0, 10090, 127⟩, ⟨10090, 22426, 0⟩, ⟨22426, 34586, 128⟩, ⟨34586, 67338, 127⟩, ⟨67338, 79674, 0⟩, ⟨79674, 80858, 128⟩, ⟨80858, 84266, 127⟩, ⟨84266, 96602, 0⟩, ⟨96602, 98810, 128⟩, ⟨98810, 510090, 127⟩, ⟨510090, 522426, 0⟩, ⟨522426, 534586, 128⟩, ⟨534586, 1010090, 127⟩, ⟨1010090, 1022426, 0⟩, ⟨1022426, 1034586, 128⟩, ⟨1034586, 1067338, 127⟩, ⟨1067338, 1079674, 0⟩, ⟨1079674, 1080858, 128⟩, ⟨1080858, 1510090, 127⟩, ⟨1510090, 1522426, 0⟩, ⟨1522426, 1534586, 128⟩, ⟨1534586, 2000000, 127⟩] },
  -- L5-SW-5-p6
  { src := 184, dst := 186, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 25991, 127⟩, ⟨25991, 38327, 0⟩, ⟨38327, 40535, 128⟩, ⟨40535, 45255, 0⟩, ⟨45255, 45927, 128⟩, ⟨45927, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1025991, 127⟩, ⟨1025991, 1038327, 0⟩, ⟨1038327, 1040535, 128⟩, ⟨1040535, 1045255, 0⟩, ⟨1045255, 1045927, 128⟩, ⟨1045927, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L5-SW-5-p4
  { src := 184, dst := 189, base := 0, entries := [⟨0, 14994, 127⟩, ⟨14994, 27330, 0⟩, ⟨27330, 29538, 128⟩, ⟨29538, 34090, 127⟩, ⟨34090, 46426, 0⟩, ⟨46426, 47610, 128⟩, ⟨47610, 81034, 127⟩, ⟨81034, 93370, 0⟩, ⟨93370, 94042, 128⟩, ⟨94042, 1014994, 127⟩, ⟨1014994, 1027330, 0⟩, ⟨1027330, 1029538, 128⟩, ⟨1029538, 1034090, 127⟩, ⟨1034090, 1046426, 0⟩, ⟨1046426, 1047610, 128⟩, ⟨1047610, 1081034, 127⟩, ⟨1081034, 1093370, 0⟩, ⟨1093370, 1094042, 128⟩, ⟨1094042, 2000000, 127⟩] },
  -- L5-SW-6-p1
  { src := 189, dst := 190, base := 0, entries := [⟨0, 25633, 127⟩, ⟨25633, 37969, 0⟩, ⟨37969, 40177, 128⟩, ⟨40177, 1025633, 127⟩, ⟨1025633, 1037969, 0⟩, ⟨1037969, 1040177, 128⟩, ⟨1040177, 2000000, 127⟩] },
  -- L5-SW-6-p0
  { src := 189, dst := 184, base := 0, entries := [⟨0, 20633, 127⟩, ⟨20633, 32969, 0⟩, ⟨32969, 35177, 128⟩, ⟨35177, 41433, 0⟩, ⟨41433, 42105, 128⟩, ⟨42105, 1020633, 127⟩, ⟨1020633, 1032969, 0⟩, ⟨1032969, 1035177, 128⟩, ⟨1035177, 1041433, 0⟩, ⟨1041433, 1042105, 128⟩, ⟨1042105, 2000000, 127⟩] }
]
def ports29 : List AutoTSN.Port := [
  -- L5-SW-6-p4
  { src := 189, dst := 194, base := 0, entries := [⟨0, 20352, 127⟩, ⟨20352, 32688, 0⟩, ⟨32688, 34896, 128⟩, ⟨34896, 37688, 0⟩, ⟨37688, 39896, 128⟩, ⟨39896, 45760, 0⟩, ⟨45760, 46432, 128⟩, ⟨46432, 50760, 0⟩, ⟨50760, 51944, 128⟩, ⟨51944, 55760, 0⟩, ⟨55760, 56944, 128⟩, ⟨56944, 84856, 127⟩, ⟨84856, 97192, 0⟩, ⟨97192, 97864, 128⟩, ⟨97864, 109912, 0⟩, ⟨109912, 114168, 128⟩, ⟨114168, 1020352, 127⟩, ⟨1020352, 1032688, 0⟩, ⟨1032688, 1034896, 128⟩, ⟨1034896, 1037688, 0⟩, ⟨1037688, 1039896, 128⟩, ⟨1039896, 1045760, 0⟩, ⟨1045760, 1046432, 128⟩, ⟨1046432, 1050760, 0⟩, ⟨1050760, 1051944, 128⟩, ⟨1051944, 1055760, 0⟩, ⟨1055760, 1056944, 128⟩, ⟨1056944, 1084856, 127⟩, ⟨1084856, 1097192, 0⟩, ⟨1097192, 1097864, 128⟩, ⟨1097864, 2000000, 127⟩] },
  -- L5-SW-6-p6
  { src := 189, dst := 191, base := 0, entries := [⟨0, 26536, 127⟩, ⟨26536, 38872, 0⟩, ⟨38872, 40056, 128⟩, ⟨40056, 1026536, 127⟩, ⟨1026536, 1038872, 0⟩, ⟨1038872, 1040056, 128⟩, ⟨1040056, 2000000, 127⟩] },
  -- L5-SW-7-p0
  { src := 194, dst := 189, base := 0, entries := [⟨0, 15275, 127⟩, ⟨15275, 27611, 0⟩, ⟨27611, 29819, 128⟩, ⟨29819, 32611, 0⟩, ⟨32611, 34819, 128⟩, ⟨34819, 37611, 0⟩, ⟨37611, 38283, 128⟩, ⟨38283, 1015275, 127⟩, ⟨1015275, 1027611, 0⟩, ⟨1027611, 1029819, 128⟩, ⟨1029819, 1032611, 0⟩, ⟨1032611, 1034819, 128⟩, ⟨1034819, 1037611, 0⟩, ⟨1037611, 1038283, 128⟩, ⟨1038283, 2000000, 127⟩] },
  -- L5-SW-7-p4
  { src := 194, dst := 198, base := 0, entries := [⟨0, 25710, 127⟩, ⟨25710, 38046, 0⟩, ⟨38046, 40254, 128⟩, ⟨40254, 43046, 0⟩, ⟨43046, 45254, 128⟩, ⟨45254, 49582, 0⟩, ⟨49582, 50254, 128⟩, ⟨50254, 55094, 0⟩, ⟨55094, 56278, 128⟩, ⟨56278, 60094, 0⟩, ⟨60094, 61278, 128⟩, ⟨61278, 65094, 0⟩, ⟨65094, 66278, 128⟩, ⟨66278, 77366, 0⟩, ⟨77366, 89526, 128⟩, ⟨89526, 101014, 0⟩, ⟨101014, 101686, 128⟩, ⟨101686, 112318, 0⟩, ⟨112318, 114526, 128⟩, ⟨114526, 117318, 0⟩, ⟨117318, 121574, 128⟩, ⟨121574, 565030, 127⟩, ⟨565030, 577366, 0⟩, ⟨577366, 589526, 128⟩, ⟨589526, 1025710, 127⟩, ⟨1025710, 1038046, 0⟩, ⟨1038046, 1040254, 128⟩, ⟨1040254, 1043046, 0⟩, ⟨1043046, 1045254, 128⟩, ⟨1045254, 1049582, 0⟩, ⟨1049582, 1050254, 128⟩, ⟨1050254, 1055094, 0⟩, ⟨1055094, 1056278, 128⟩, ⟨1056278, 1060094, 0⟩, ⟨1060094, 1061278, 128⟩, ⟨1061278, 1065094, 0⟩, ⟨1065094, 1066278, 128⟩, ⟨1066278, 1077366, 0⟩, ⟨1077366, 1089526, 128⟩, ⟨1089526, 1101014, 0⟩, ⟨1101014, 1101686, 128⟩, ⟨1101686, 1565030, 127⟩, ⟨1565030, 1577366, 0⟩, ⟨1577366, 1589526, 128⟩, ⟨1589526, 2000000, 127⟩] },
  -- L5-SW-8-p1
  { src := 198, dst := 199, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L5-SW-8-p3
  { src := 198, dst := 201, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L5-SW-8-p4
  { src := 198, dst := 161, base := 0, entries := [⟨0, 26068, 127⟩, ⟨26068, 38404, 0⟩, ⟨38404, 39076, 128⟩, ⟨39076, 43404, 0⟩, ⟨43404, 45612, 128⟩, ⟨45612, 48404, 0⟩, ⟨48404, 50612, 128⟩, ⟨50612, 53404, 0⟩, ⟨53404, 54076, 128⟩, ⟨54076, 59428, 0⟩, ⟨59428, 60612, 128⟩, ⟨60612, 64428, 0⟩, ⟨64428, 65612, 128⟩, ⟨65612, 69428, 0⟩, ⟨69428, 70612, 128⟩, ⟨70612, 74428, 0⟩, ⟨74428, 75612, 128⟩, ⟨75612, 80340, 127⟩, ⟨80340, 92676, 0⟩, ⟨92676, 105508, 128⟩, ⟨105508, 117676, 0⟩, ⟨117676, 119884, 128⟩, ⟨119884, 124724, 0⟩, ⟨124724, 128980, 128⟩, ⟨128980, 580340, 127⟩, ⟨580340, 592676, 0⟩, ⟨592676, 605508, 128⟩, ⟨605508, 1026068, 127⟩, ⟨1026068, 1038404, 0⟩, ⟨1038404, 1039076, 128⟩, ⟨1039076, 1043404, 0⟩, ⟨1043404, 1045612, 128⟩, ⟨1045612, 1048404, 0⟩, ⟨1048404, 1050612, 128⟩, ⟨1050612, 1053404, 0⟩, ⟨1053404, 1054076, 128⟩, ⟨1054076, 1059428, 0⟩, ⟨1059428, 1060612, 128⟩, ⟨1060612, 1064428, 0⟩, ⟨1064428, 1065612, 128⟩, ⟨1065612, 1069428, 0⟩, ⟨1069428, 1070612, 128⟩, ⟨1070612, 1074428, 0⟩, ⟨1074428, 1075612, 128⟩, ⟨1075612, 1080340, 127⟩, ⟨1080340, 1092676, 0⟩, ⟨1092676, 1105508, 128⟩, ⟨1105508, 1580340, 127⟩, ⟨1580340, 1592676, 0⟩, ⟨1592676, 1605508, 128⟩, ⟨1605508, 2000000, 127⟩] },
  -- L5-SW-8-p0
  { src := 198, dst := 194, base := 0, entries := [⟨0, 9917, 127⟩, ⟨9917, 22253, 0⟩, ⟨22253, 24461, 128⟩, ⟨24461, 27253, 0⟩, ⟨27253, 29461, 128⟩, ⟨29461, 33789, 0⟩, ⟨33789, 34461, 128⟩, ⟨34461, 1009917, 127⟩, ⟨1009917, 1022253, 0⟩, ⟨1022253, 1024461, 128⟩, ⟨1024461, 1027253, 0⟩, ⟨1027253, 1029461, 128⟩, ⟨1029461, 1033789, 0⟩, ⟨1033789, 1034461, 128⟩, ⟨1034461, 2000000, 127⟩] },
  -- L5-TST-4-p1
  { src := 182, dst := 180, base := 0, entries := [⟨0, 79033, 127⟩, ⟨79033, 91369, 0⟩, ⟨91369, 93577, 128⟩, ⟨93577, 2000000, 127⟩] },
  -- L5-TST-7-p0
  { src := 196, dst := 194, base := 0, entries := [⟨0, 94749, 127⟩, ⟨94749, 107085, 0⟩, ⟨107085, 109293, 128⟩, ⟨109293, 2000000, 127⟩] },
  -- L5-WC-6-p0
  { src := 191, dst := 189, base := 0, entries := [⟨0, 90295, 127⟩, ⟨90295, 102631, 0⟩, ⟨102631, 106887, 128⟩, ⟨106887, 2000000, 127⟩] }
]
def ports30 : List AutoTSN.Port := [
  -- L6-CAM-2-p0
  { src := 213, dst := 211, base := 0, entries := [⟨0, 62083, 127⟩, ⟨62083, 74419, 0⟩, ⟨74419, 86579, 128⟩, ⟨86579, 562083, 127⟩, ⟨562083, 574419, 0⟩, ⟨574419, 586579, 128⟩, ⟨586579, 1062083, 127⟩, ⟨1062083, 1074419, 0⟩, ⟨1074419, 1086579, 128⟩, ⟨1086579, 1562083, 127⟩, ⟨1562083, 1574419, 0⟩, ⟨1574419, 1586579, 128⟩, ⟨1586579, 2000000, 127⟩] },
  -- L6-CAM-3-p1
  { src := 217, dst := 216, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L6-CAM-4-p0
  { src := 223, dst := 221, base := 0, entries := [⟨0, 7143, 127⟩, ⟨7143, 19479, 0⟩, ⟨19479, 31639, 128⟩, ⟨31639, 507143, 127⟩, ⟨507143, 519479, 0⟩, ⟨519479, 531639, 128⟩, ⟨531639, 1007143, 127⟩, ⟨1007143, 1019479, 0⟩, ⟨1019479, 1031639, 128⟩, ⟨1031639, 1507143, 127⟩, ⟨1507143, 1519479, 0⟩, ⟨1519479, 1531639, 128⟩, ⟨1531639, 2000000, 127⟩] },
  -- L6-CAM-6-p0
  { src := 232, dst := 231, base := 0, entries := [⟨0, 34613, 127⟩, ⟨34613, 46949, 0⟩, ⟨46949, 59109, 128⟩, ⟨59109, 534613, 127⟩, ⟨534613, 546949, 0⟩, ⟨546949, 559109, 128⟩, ⟨559109, 1034613, 127⟩, ⟨1034613, 1046949, 0⟩, ⟨1046949, 1059109, 128⟩, ⟨1059109, 1534613, 127⟩, ⟨1534613, 1546949, 0⟩, ⟨1546949, 1559109, 128⟩, ⟨1559109, 2000000, 127⟩] },
  -- L6-CAM-7-p0
  { src := 236, dst := 235, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L6-DRV-1A-p1
  { src := 208, dst := 207, base := 0, entries := [⟨0, 27466, 0⟩, ⟨27466, 34186, 128⟩, ⟨34186, 904106, 127⟩, ⟨904106, 1027466, 0⟩, ⟨1027466, 1034186, 128⟩, ⟨1034186, 1904106, 127⟩, ⟨1904106, 2000000, 0⟩] },
  -- L6-DRV-1B-p1
  { src := 210, dst := 207, base := 0, entries := [⟨0, 32466, 0⟩, ⟨32466, 39186, 128⟩, ⟨39186, 909106, 127⟩, ⟨909106, 1032466, 0⟩, ⟨1032466, 1039186, 128⟩, ⟨1039186, 1909106, 127⟩, ⟨1909106, 2000000, 0⟩] },
  -- L6-DRV-2A-p1
  { src := 212, dst := 211, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L6-DRV-2B-p1
  { src := 215, dst := 211, base := 0, entries := [⟨0, 18644, 0⟩, ⟨18644, 25364, 128⟩, ⟨25364, 395284, 127⟩, ⟨395284, 518644, 0⟩, ⟨518644, 525364, 128⟩, ⟨525364, 895284, 127⟩, ⟨895284, 1018644, 0⟩, ⟨1018644, 1025364, 128⟩, ⟨1025364, 1395284, 127⟩, ⟨1395284, 1518644, 0⟩, ⟨1518644, 1525364, 128⟩, ⟨1525364, 1895284, 127⟩, ⟨1895284, 2000000, 0⟩] },
  -- L6-DRV-4A-p1
  { src := 222, dst := 221, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L6-DRV-4B-p1
  { src := 225, dst := 221, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 382640, 127⟩, ⟨382640, 506000, 0⟩, ⟨506000, 512720, 128⟩, ⟨512720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1382640, 127⟩, ⟨1382640, 1506000, 0⟩, ⟨1506000, 1512720, 128⟩, ⟨1512720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L6-DRV-5-p0
  { src := 228, dst := 226, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L6-DRV-8A-p0
  { src := 241, dst := 240, base := 0, entries := [⟨0, 37466, 0⟩, ⟨37466, 44186, 128⟩, ⟨44186, 914106, 127⟩, ⟨914106, 1037466, 0⟩, ⟨1037466, 1044186, 128⟩, ⟨1044186, 1914106, 127⟩, ⟨1914106, 2000000, 0⟩] },
  -- L6-DRV-8B-p0
  { src := 243, dst := 240, base := 0, entries := [⟨0, 42466, 0⟩, ⟨42466, 49186, 128⟩, ⟨49186, 919106, 127⟩, ⟨919106, 1042466, 0⟩, ⟨1042466, 1049186, 128⟩, ⟨1049186, 1919106, 127⟩, ⟨1919106, 2000000, 0⟩] },
  -- L6-EDGE-p0
  { src := 206, dst := 202, base := 0, entries := [⟨0, 84529, 127⟩, ⟨84529, 96865, 0⟩, ⟨96865, 107233, 128⟩, ⟨107233, 2000000, 127⟩] },
  -- L6-HMI-p1
  { src := 205, dst := 202, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L6-IO-1-p1
  { src := 209, dst := 207, base := 0, entries := [⟨0, 77874, 0⟩, ⟨77874, 89714, 128⟩, ⟨89714, 954514, 127⟩, ⟨954514, 1077874, 0⟩, ⟨1077874, 1089714, 128⟩, ⟨1089714, 1954514, 127⟩, ⟨1954514, 2000000, 0⟩] },
  -- L6-IO-2-p0
  { src := 214, dst := 211, base := 0, entries := [⟨0, 107860, 0⟩, ⟨107860, 119700, 128⟩, ⟨119700, 984500, 127⟩, ⟨984500, 1107860, 0⟩, ⟨1107860, 1119700, 128⟩, ⟨1119700, 1984500, 127⟩, ⟨1984500, 2000000, 0⟩] }
]
def ports31 : List AutoTSN.Port := [
  -- L6-IO-3-p0
  { src := 219, dst := 216, base := 0, entries := [⟨0, 98526, 0⟩, ⟨98526, 110366, 128⟩, ⟨110366, 975166, 127⟩, ⟨975166, 1098526, 0⟩, ⟨1098526, 1110366, 128⟩, ⟨1110366, 1975166, 127⟩, ⟨1975166, 2000000, 0⟩] },
  -- L6-IO-4-p0
  { src := 224, dst := 221, base := 0, entries := [⟨0, 89192, 0⟩, ⟨89192, 101032, 128⟩, ⟨101032, 965832, 127⟩, ⟨965832, 1089192, 0⟩, ⟨1089192, 1101032, 128⟩, ⟨1101032, 1965832, 127⟩, ⟨1965832, 2000000, 0⟩] },
  -- L6-IO-5-p0
  { src := 229, dst := 226, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L6-IO-6-p0
  { src := 234, dst := 231, base := 0, entries := [⟨0, 81366, 0⟩, ⟨81366, 93206, 128⟩, ⟨93206, 958006, 127⟩, ⟨958006, 1081366, 0⟩, ⟨1081366, 1093206, 128⟩, ⟨1093206, 1958006, 127⟩, ⟨1958006, 2000000, 0⟩] },
  -- L6-IO-7-p0
  { src := 238, dst := 235, base := 0, entries := [⟨0, 52500, 0⟩, ⟨52500, 64340, 128⟩, ⟨64340, 929140, 127⟩, ⟨929140, 1052500, 0⟩, ⟨1052500, 1064340, 128⟩, ⟨1064340, 1929140, 127⟩, ⟨1929140, 2000000, 0⟩] },
  -- L6-IO-8-p0
  { src := 242, dst := 240, base := 0, entries := [⟨0, 61834, 0⟩, ⟨61834, 73674, 128⟩, ⟨73674, 938474, 127⟩, ⟨938474, 1061834, 0⟩, ⟨1061834, 1073674, 128⟩, ⟨1073674, 1938474, 127⟩, ⟨1938474, 2000000, 0⟩] },
  -- L6-LC-3-p1
  { src := 220, dst := 216, base := 0, entries := [⟨0, 29822, 0⟩, ⟨29822, 36542, 128⟩, ⟨36542, 906462, 127⟩, ⟨906462, 1029822, 0⟩, ⟨1029822, 1036542, 128⟩, ⟨1036542, 1906462, 127⟩, ⟨1906462, 2000000, 0⟩] },
  -- L6-LC-7-p0
  { src := 239, dst := 235, base := 0, entries := [⟨0, 474692, 127⟩, ⟨474692, 598052, 0⟩, ⟨598052, 604772, 128⟩, ⟨604772, 1474692, 127⟩, ⟨1474692, 1598052, 0⟩, ⟨1598052, 1604772, 128⟩, ⟨1604772, 2000000, 127⟩] },
  -- L6-PLC-p1
  { src := 203, dst := 202, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 11000, 0⟩, ⟨11000, 13880, 128⟩, ⟨13880, 16000, 0⟩, ⟨16000, 20928, 128⟩, ⟨20928, 23208, 0⟩, ⟨23208, 26088, 128⟩, ⟨26088, 29464, 0⟩, ⟨29464, 31672, 128⟩, ⟨31672, 34944, 0⟩, ⟨34944, 47360, 128⟩, ⟨47360, 56140, 127⟩, ⟨56140, 68476, 0⟩, ⟨68476, 71356, 128⟩, ⟨71356, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 501672, 128⟩, ⟨501672, 506000, 0⟩, ⟨506000, 506672, 128⟩, ⟨506672, 511000, 0⟩, ⟨511000, 511672, 128⟩, ⟨511672, 516000, 0⟩, ⟨516000, 516672, 128⟩, ⟨516672, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1011000, 0⟩, ⟨1011000, 1013880, 128⟩, ⟨1013880, 1016000, 0⟩, ⟨1016000, 1016672, 128⟩, ⟨1016672, 1023208, 0⟩, ⟨1023208, 1026088, 128⟩, ⟨1026088, 1029464, 0⟩, ⟨1029464, 1031672, 128⟩, ⟨1031672, 1056140, 127⟩, ⟨1056140, 1068476, 0⟩, ⟨1068476, 1071356, 128⟩, ⟨1071356, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1501672, 128⟩, ⟨1501672, 1506000, 0⟩, ⟨1506000, 1506672, 128⟩, ⟨1506672, 1511000, 0⟩, ⟨1511000, 1511672, 128⟩, ⟨1511672, 1516000, 0⟩, ⟨1516000, 1516672, 128⟩, ⟨1516672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L6-PLC-5-p1
  { src := 227, dst := 226, base := 0, entries := [⟨0, 32047, 127⟩, ⟨32047, 44383, 0⟩, ⟨44383, 47263, 128⟩, ⟨47263, 284255, 127⟩, ⟨284255, 296591, 0⟩, ⟨296591, 297263, 128⟩, ⟨297263, 534255, 127⟩, ⟨534255, 546591, 0⟩, ⟨546591, 547263, 128⟩, ⟨547263, 784255, 127⟩, ⟨784255, 796591, 0⟩, ⟨796591, 797263, 128⟩, ⟨797263, 1032047, 127⟩, ⟨1032047, 1044383, 0⟩, ⟨1044383, 1047263, 128⟩, ⟨1047263, 1284255, 127⟩, ⟨1284255, 1296591, 0⟩, ⟨1296591, 1297263, 128⟩, ⟨1297263, 1534255, 127⟩, ⟨1534255, 1546591, 0⟩, ⟨1546591, 1547263, 128⟩, ⟨1547263, 1784255, 127⟩, ⟨1784255, 1796591, 0⟩, ⟨1796591, 1797263, 128⟩, ⟨1797263, 2000000, 127⟩] },
  -- L6-RC-3-p0
  { src := 218, dst := 216, base := 0, entries := [⟨0, 27405, 127⟩, ⟨27405, 39741, 0⟩, ⟨39741, 41949, 128⟩, ⟨41949, 1027405, 127⟩, ⟨1027405, 1039741, 0⟩, ⟨1039741, 1041949, 128⟩, ⟨1041949, 2000000, 127⟩] },
  -- L6-RC-7-p0
  { src := 237, dst := 235, base := 0, entries := [⟨0, 37763, 127⟩, ⟨37763, 50099, 0⟩, ⟨50099, 52307, 128⟩, ⟨52307, 1037763, 127⟩, ⟨1037763, 1050099, 0⟩, ⟨1050099, 1052307, 128⟩, ⟨1052307, 2000000, 127⟩] },
  -- L6-SIO-5-p0
  { src := 230, dst := 226, base := 0, entries := [⟨0, 460328, 127⟩, ⟨460328, 583688, 0⟩, ⟨583688, 590408, 128⟩, ⟨590408, 1460328, 127⟩, ⟨1460328, 1583688, 0⟩, ⟨1583688, 1590408, 128⟩, ⟨1590408, 2000000, 127⟩] },
  -- L6-SPLC-p0
  { src := 204, dst := 202, base := 0, entries := [⟨0, 13696, 0⟩, ⟨13696, 20416, 128⟩, ⟨20416, 27840, 0⟩, ⟨27840, 41280, 128⟩, ⟨41280, 890336, 127⟩, ⟨890336, 1013696, 0⟩, ⟨1013696, 1020416, 128⟩, ⟨1020416, 1027840, 0⟩, ⟨1027840, 1041280, 128⟩, ⟨1041280, 1890336, 127⟩, ⟨1890336, 2000000, 0⟩] },
  -- L6-SW-0-p3
  { src := 202, dst := 328, base := 0, entries := [⟨0, 40981, 127⟩, ⟨40981, 42215, 0⟩, ⟨42215, 42641, 128⟩, ⟨42641, 72465, 127⟩, ⟨72465, 73699, 0⟩, ⟨73699, 73920, 128⟩, ⟨73920, 109014, 127⟩, ⟨109014, 110248, 0⟩, ⟨110248, 111064, 128⟩, ⟨111064, 1072465, 127⟩, ⟨1072465, 1073699, 0⟩, ⟨1073699, 1073920, 128⟩, ⟨1073920, 2000000, 127⟩] }
]
def ports32 : List AutoTSN.Port := [
  -- L6-SW-0-p6
  { src := 202, dst := 206, base := 0, entries := [⟨0, 11607, 127⟩, ⟨11607, 23943, 0⟩, ⟨23943, 28199, 128⟩, ⟨28199, 83568, 127⟩, ⟨83568, 95904, 0⟩, ⟨95904, 132384, 128⟩, ⟨132384, 583568, 127⟩, ⟨583568, 595904, 0⟩, ⟨595904, 632384, 128⟩, ⟨632384, 1083568, 127⟩, ⟨1083568, 1095904, 0⟩, ⟨1095904, 1132384, 128⟩, ⟨1132384, 1583568, 127⟩, ⟨1583568, 1595904, 0⟩, ⟨1595904, 1632384, 128⟩, ⟨1632384, 2000000, 127⟩] },
  -- L6-SW-0-p4
  { src := 202, dst := 205, base := 0, entries := [⟨0, 38039, 127⟩, ⟨38039, 50375, 0⟩, ⟨50375, 58535, 128⟩, ⟨58535, 2000000, 127⟩] },
  -- L6-SW-0-p0
  { src := 202, dst := 203, base := 0, entries := [⟨0, 5234, 0⟩, ⟨5234, 6418, 128⟩, ⟨6418, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 26048, 0⟩, ⟨26048, 26720, 128⟩, ⟨26720, 31048, 0⟩, ⟨31048, 31720, 128⟩, ⟨31720, 36048, 0⟩, ⟨36048, 36720, 128⟩, ⟨36720, 41048, 0⟩, ⟨41048, 41720, 128⟩, ⟨41720, 46048, 0⟩, ⟨46048, 46720, 128⟩, ⟨46720, 51048, 0⟩, ⟨51048, 51720, 128⟩, ⟨51720, 56048, 0⟩, ⟨56048, 56720, 128⟩, ⟨56720, 61048, 0⟩, ⟨61048, 63256, 128⟩, ⟨63256, 66048, 0⟩, ⟨66048, 68256, 128⟩, ⟨68256, 71048, 0⟩, ⟨71048, 73256, 128⟩, ⟨73256, 76048, 0⟩, ⟨76048, 77232, 128⟩, ⟨77232, 81048, 0⟩, ⟨81048, 82232, 128⟩, ⟨82232, 86048, 0⟩, ⟨86048, 88256, 128⟩, ⟨88256, 91862, 0⟩, ⟨91862, 94070, 128⟩, ⟨94070, 97088, 0⟩, ⟨97088, 98272, 128⟩, ⟨98272, 102088, 0⟩, ⟨102088, 104296, 128⟩, ⟨104296, 109248, 0⟩, ⟨109248, 110432, 128⟩, ⟨110432, 121408, 0⟩, ⟨121408, 122592, 128⟩, ⟨122592, 126408, 0⟩, ⟨126408, 127592, 128⟩, ⟨127592, 131408, 0⟩, ⟨131408, 132592, 128⟩, ⟨132592, 136408, 0⟩, ⟨136408, 138616, 128⟩, ⟨138616, 506068, 127⟩, ⟨506068, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 526048, 0⟩, ⟨526048, 526720, 128⟩, ⟨526720, 531048, 0⟩, ⟨531048, 531720, 128⟩, ⟨531720, 536048, 0⟩, ⟨536048, 536720, 128⟩, ⟨536720, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1026048, 0⟩, ⟨1026048, 1026720, 128⟩, ⟨1026720, 1031048, 0⟩, ⟨1031048, 1031720, 128⟩, ⟨1031720, 1036048, 0⟩, ⟨1036048, 1036720, 128⟩, ⟨1036720, 1041048, 0⟩, ⟨1041048, 1041720, 128⟩, ⟨1041720, 1046048, 0⟩, ⟨1046048, 1046720, 128⟩, ⟨1046720, 1051048, 0⟩, ⟨1051048, 1051720, 128⟩, ⟨1051720, 1056048, 0⟩, ⟨1056048, 1056720, 128⟩, ⟨1056720, 1061048, 0⟩, ⟨1061048, 1063256, 128⟩, ⟨1063256, 1066048, 0⟩, ⟨1066048, 1068256, 128⟩, ⟨1068256, 1071048, 0⟩, ⟨1071048, 1073256, 128⟩, ⟨1073256, 1076048, 0⟩, ⟨1076048, 1077232, 128⟩, ⟨1077232, 1081048, 0⟩, ⟨1081048, 1082232, 128⟩, ⟨1082232, 1086048, 0⟩, ⟨1086048, 1088256, 128⟩, ⟨1088256, 1097088, 0⟩, ⟨1097088, 1098272, 128⟩, ⟨1098272, 1109248, 0⟩, ⟨1109248, 1110432, 128⟩, ⟨1110432, 1121408, 0⟩, ⟨1121408, 1122592, 128⟩, ⟨1122592, 1126408, 0⟩, ⟨1126408, 1127592, 128⟩, ⟨1127592, 1131408, 0⟩, ⟨1131408, 1132592, 128⟩, ⟨1132592, 1506068, 127⟩, ⟨1506068, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1526048, 0⟩, ⟨1526048, 1526720, 128⟩, ⟨1526720, 1531048, 0⟩, ⟨1531048, 1531720, 128⟩, ⟨1531720, 1536048, 0⟩, ⟨1536048, 1536720, 128⟩, ⟨1536720, 1992898, 127⟩, ⟨1992898, 2000000, 0⟩] },
  -- L6-SW-0-p11
  { src := 202, dst := 204, base := 0, entries := [⟨0, 51048, 0⟩, ⟨51048, 57768, 128⟩, ⟨57768, 485376, 127⟩, ⟨485376, 608736, 0⟩, ⟨608736, 622176, 128⟩, ⟨622176, 927688, 127⟩, ⟨927688, 1051048, 0⟩, ⟨1051048, 1057768, 128⟩, ⟨1057768, 1485376, 127⟩, ⟨1485376, 1608736, 0⟩, ⟨1608736, 1622176, 128⟩, ⟨1622176, 1927688, 127⟩, ⟨1927688, 2000000, 0⟩] },
  -- L6-SW-0-p1
  { src := 202, dst := 207, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 14687, 0⟩, ⟨14687, 15359, 128⟩, ⟨15359, 19687, 0⟩, ⟨19687, 20359, 128⟩, ⟨20359, 29103, 0⟩, ⟨29103, 29775, 128⟩, ⟨29775, 34687, 0⟩, ⟨34687, 36895, 128⟩, ⟨36895, 44295, 0⟩, ⟨44295, 44967, 128⟩, ⟨44967, 62035, 127⟩, ⟨62035, 74371, 0⟩, ⟨74371, 75043, 128⟩, ⟨75043, 492351, 127⟩, ⟨492351, 504687, 0⟩, ⟨504687, 505359, 128⟩, ⟨505359, 509687, 0⟩, ⟨509687, 510359, 128⟩, ⟨510359, 514687, 0⟩, ⟨514687, 515359, 128⟩, ⟨515359, 519687, 0⟩, ⟨519687, 520359, 128⟩, ⟨520359, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1014687, 0⟩, ⟨1014687, 1015359, 128⟩, ⟨1015359, 1019687, 0⟩, ⟨1019687, 1020359, 128⟩, ⟨1020359, 1029103, 0⟩, ⟨1029103, 1029775, 128⟩, ⟨1029775, 1034687, 0⟩, ⟨1034687, 1036895, 128⟩, ⟨1036895, 1044295, 0⟩, ⟨1044295, 1044967, 128⟩, ⟨1044967, 1062035, 127⟩, ⟨1062035, 1074371, 0⟩, ⟨1074371, 1075043, 128⟩, ⟨1075043, 1492351, 127⟩, ⟨1492351, 1504687, 0⟩, ⟨1504687, 1505359, 128⟩, ⟨1505359, 1509687, 0⟩, ⟨1509687, 1510359, 128⟩, ⟨1510359, 1514687, 0⟩, ⟨1514687, 1515359, 128⟩, ⟨1515359, 1519687, 0⟩, ⟨1519687, 1520359, 128⟩, ⟨1520359, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] }
]
def ports33 : List AutoTSN.Port := [
  -- L6-SW-0-p9
  { src := 202, dst := 240, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 16895, 0⟩, ⟨16895, 19103, 128⟩, ⟨19103, 23431, 0⟩, ⟨23431, 24103, 128⟩, ⟨24103, 28431, 0⟩, ⟨28431, 30639, 128⟩, ⟨30639, 37575, 0⟩, ⟨37575, 38247, 128⟩, ⟨38247, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1016895, 0⟩, ⟨1016895, 1019103, 128⟩, ⟨1019103, 1023431, 0⟩, ⟨1023431, 1024103, 128⟩, ⟨1024103, 1028431, 0⟩, ⟨1028431, 1030639, 128⟩, ⟨1030639, 1037575, 0⟩, ⟨1037575, 1038247, 128⟩, ⟨1038247, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] },
  -- L6-SW-1-p3
  { src := 207, dst := 208, base := 0, entries := [⟨0, 78193, 0⟩, ⟨78193, 84913, 128⟩, ⟨84913, 954833, 127⟩, ⟨954833, 1078193, 0⟩, ⟨1078193, 1084913, 128⟩, ⟨1084913, 1954833, 127⟩, ⟨1954833, 2000000, 0⟩] },
  -- L6-SW-1-p1
  { src := 207, dst := 210, base := 0, entries := [⟨0, 32925, 0⟩, ⟨32925, 39645, 128⟩, ⟨39645, 909565, 127⟩, ⟨909565, 1032925, 0⟩, ⟨1032925, 1039645, 128⟩, ⟨1039645, 1909565, 127⟩, ⟨1909565, 2000000, 0⟩] },
  -- L6-SW-1-p2
  { src := 207, dst := 202, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 37226, 0⟩, ⟨37226, 37898, 128⟩, ⟨37898, 42226, 0⟩, ⟨42226, 42898, 128⟩, ⟨42898, 47226, 0⟩, ⟨47226, 47898, 128⟩, ⟨47898, 55690, 0⟩, ⟨55690, 57898, 128⟩, ⟨57898, 68258, 127⟩, ⟨68258, 80594, 0⟩, ⟨80594, 93938, 128⟩, ⟨93938, 104914, 0⟩, ⟨104914, 118258, 128⟩, ⟨118258, 122074, 0⟩, ⟨122074, 123258, 128⟩, ⟨123258, 127074, 0⟩, ⟨127074, 128258, 128⟩, ⟨128258, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 522226, 0⟩, ⟨522226, 522898, 128⟩, ⟨522898, 527226, 0⟩, ⟨527226, 527898, 128⟩, ⟨527898, 532226, 0⟩, ⟨532226, 532898, 128⟩, ⟨532898, 568258, 127⟩, ⟨568258, 580594, 0⟩, ⟨580594, 592754, 128⟩, ⟨592754, 604914, 0⟩, ⟨604914, 617074, 128⟩, ⟨617074, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1037226, 0⟩, ⟨1037226, 1037898, 128⟩, ⟨1037898, 1042226, 0⟩, ⟨1042226, 1042898, 128⟩, ⟨1042898, 1047226, 0⟩, ⟨1047226, 1047898, 128⟩, ⟨1047898, 1055690, 0⟩, ⟨1055690, 1057898, 128⟩, ⟨1057898, 1068258, 127⟩, ⟨1068258, 1080594, 0⟩, ⟨1080594, 1093938, 128⟩, ⟨1093938, 1104914, 0⟩, ⟨1104914, 1118258, 128⟩, ⟨1118258, 1122074, 0⟩, ⟨1122074, 1123258, 128⟩, ⟨1123258, 1127074, 0⟩, ⟨1127074, 1128258, 128⟩, ⟨1128258, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1522226, 0⟩, ⟨1522226, 1522898, 128⟩, ⟨1522898, 1527226, 0⟩, ⟨1527226, 1527898, 128⟩, ⟨1527898, 1532226, 0⟩, ⟨1532226, 1532898, 128⟩, ⟨1532898, 1568258, 127⟩, ⟨1568258, 1580594, 0⟩, ⟨1580594, 1592754, 128⟩, ⟨1592754, 1604914, 0⟩, ⟨1604914, 1617074, 128⟩, ⟨1617074, 2000000, 127⟩] },
  -- L6-SW-1-p5
  { src := 207, dst := 211, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 18509, 0⟩, ⟨18509, 19181, 128⟩, ⟨19181, 23509, 0⟩, ⟨23509, 24181, 128⟩, ⟨24181, 27709, 127⟩, ⟨27709, 40045, 0⟩, ⟨40045, 42253, 128⟩, ⟨42253, 48117, 0⟩, ⟨48117, 48789, 128⟩, ⟨48789, 496173, 127⟩, ⟨496173, 508509, 0⟩, ⟨508509, 509181, 128⟩, ⟨509181, 513509, 0⟩, ⟨513509, 514181, 128⟩, ⟨514181, 518509, 0⟩, ⟨518509, 519181, 128⟩, ⟨519181, 523509, 0⟩, ⟨523509, 524181, 128⟩, ⟨524181, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1018509, 0⟩, ⟨1018509, 1019181, 128⟩, ⟨1019181, 1023509, 0⟩, ⟨1023509, 1024181, 128⟩, ⟨1024181, 1027709, 127⟩, ⟨1027709, 1040045, 0⟩, ⟨1040045, 1042253, 128⟩, ⟨1042253, 1048117, 0⟩, ⟨1048117, 1048789, 128⟩, ⟨1048789, 1496173, 127⟩, ⟨1496173, 1508509, 0⟩, ⟨1508509, 1509181, 128⟩, ⟨1509181, 1513509, 0⟩, ⟨1513509, 1514181, 128⟩, ⟨1514181, 1518509, 0⟩, ⟨1518509, 1519181, 128⟩, ⟨1519181, 1523509, 0⟩, ⟨1523509, 1524181, 128⟩, ⟨1524181, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L6-SW-2-p3
  { src := 211, dst := 212, base := 0, entries := [⟨0, 22331, 0⟩, ⟨22331, 29051, 128⟩, ⟨29051, 398971, 127⟩, ⟨398971, 522331, 0⟩, ⟨522331, 529051, 128⟩, ⟨529051, 898971, 127⟩, ⟨898971, 1022331, 0⟩, ⟨1022331, 1029051, 128⟩, ⟨1029051, 1398971, 127⟩, ⟨1398971, 1522331, 0⟩, ⟨1522331, 1529051, 128⟩, ⟨1529051, 1898971, 127⟩, ⟨1898971, 2000000, 0⟩] }
]
def ports34 : List AutoTSN.Port := [
  -- L6-SW-2-p1
  { src := 211, dst := 215, base := 0, entries := [⟨0, 27331, 0⟩, ⟨27331, 34051, 128⟩, ⟨34051, 403971, 127⟩, ⟨403971, 527331, 0⟩, ⟨527331, 534051, 128⟩, ⟨534051, 903971, 127⟩, ⟨903971, 1027331, 0⟩, ⟨1027331, 1034051, 128⟩, ⟨1034051, 1403971, 127⟩, ⟨1403971, 1527331, 0⟩, ⟨1527331, 1534051, 128⟩, ⟨1534051, 1903971, 127⟩, ⟨1903971, 2000000, 0⟩] },
  -- L6-SW-2-p7
  { src := 211, dst := 207, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 29076, 128⟩, ⟨29076, 31068, 127⟩, ⟨31068, 43404, 0⟩, ⟨43404, 44076, 128⟩, ⟨44076, 50332, 0⟩, ⟨50332, 52540, 128⟩, ⟨52540, 52948, 127⟩, ⟨52948, 65284, 0⟩, ⟨65284, 77444, 128⟩, ⟨77444, 89604, 0⟩, ⟨89604, 101764, 128⟩, ⟨101764, 112740, 0⟩, ⟨112740, 113924, 128⟩, ⟨113924, 117740, 0⟩, ⟨117740, 118924, 128⟩, ⟨118924, 122740, 0⟩, ⟨122740, 123924, 128⟩, ⟨123924, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 523404, 0⟩, ⟨523404, 524076, 128⟩, ⟨524076, 528404, 0⟩, ⟨528404, 529076, 128⟩, ⟨529076, 552948, 127⟩, ⟨552948, 565284, 0⟩, ⟨565284, 577444, 128⟩, ⟨577444, 589604, 0⟩, ⟨589604, 601764, 128⟩, ⟨601764, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1029076, 128⟩, ⟨1029076, 1031068, 127⟩, ⟨1031068, 1043404, 0⟩, ⟨1043404, 1044076, 128⟩, ⟨1044076, 1050332, 0⟩, ⟨1050332, 1052540, 128⟩, ⟨1052540, 1052948, 127⟩, ⟨1052948, 1065284, 0⟩, ⟨1065284, 1077444, 128⟩, ⟨1077444, 1089604, 0⟩, ⟨1089604, 1101764, 128⟩, ⟨1101764, 1112740, 0⟩, ⟨1112740, 1113924, 128⟩, ⟨1113924, 1117740, 0⟩, ⟨1117740, 1118924, 128⟩, ⟨1118924, 1122740, 0⟩, ⟨1122740, 1123924, 128⟩, ⟨1123924, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1523404, 0⟩, ⟨1523404, 1524076, 128⟩, ⟨1524076, 1528404, 0⟩, ⟨1528404, 1529076, 128⟩, ⟨1529076, 1552948, 127⟩, ⟨1552948, 1565284, 0⟩, ⟨1565284, 1577444, 128⟩, ⟨1577444, 1589604, 0⟩, ⟨1589604, 1601764, 128⟩, ⟨1601764, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L6-SW-2-p5
  { src := 211, dst := 216, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 13003, 128⟩, ⟨13003, 17331, 0⟩, ⟨17331, 18003, 128⟩, ⟨18003, 33067, 127⟩, ⟨33067, 45403, 0⟩, ⟨45403, 47611, 128⟩, ⟨47611, 51939, 0⟩, ⟨51939, 52611, 128⟩, ⟨52611, 499995, 127⟩, ⟨499995, 512331, 0⟩, ⟨512331, 513003, 128⟩, ⟨513003, 517331, 0⟩, ⟨517331, 518003, 128⟩, ⟨518003, 999995, 127⟩, ⟨999995, 1012331, 0⟩, ⟨1012331, 1013003, 128⟩, ⟨1013003, 1017331, 0⟩, ⟨1017331, 1018003, 128⟩, ⟨1018003, 1033067, 127⟩, ⟨1033067, 1045403, 0⟩, ⟨1045403, 1047611, 128⟩, ⟨1047611, 1051939, 0⟩, ⟨1051939, 1052611, 128⟩, ⟨1052611, 1499995, 127⟩, ⟨1499995, 1512331, 0⟩, ⟨1512331, 1513003, 128⟩, ⟨1513003, 1517331, 0⟩, ⟨1517331, 1518003, 128⟩, ⟨1518003, 1999995, 127⟩, ⟨1999995, 2000000, 0⟩] },
  -- L6-SW-3-p0
  { src := 216, dst := 218, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 38425, 127⟩, ⟨38425, 50761, 0⟩, ⟨50761, 52969, 128⟩, ⟨52969, 55761, 0⟩, ⟨55761, 56433, 128⟩, ⟨56433, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1038425, 127⟩, ⟨1038425, 1050761, 0⟩, ⟨1050761, 1052969, 128⟩, ⟨1052969, 1055761, 0⟩, ⟨1055761, 1056433, 128⟩, ⟨1056433, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L6-SW-3-p7
  { src := 216, dst := 211, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 27246, 127⟩, ⟨27246, 39582, 0⟩, ⟨39582, 40254, 128⟩, ⟨40254, 44974, 0⟩, ⟨44974, 47182, 128⟩, ⟨47182, 49974, 0⟩, ⟨49974, 62134, 128⟩, ⟨62134, 96070, 127⟩, ⟨96070, 108406, 0⟩, ⟨108406, 109590, 128⟩, ⟨109590, 113406, 0⟩, ⟨113406, 114590, 128⟩, ⟨114590, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 519582, 0⟩, ⟨519582, 520254, 128⟩, ⟨520254, 537638, 127⟩, ⟨537638, 549974, 0⟩, ⟨549974, 562134, 128⟩, ⟨562134, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1027246, 127⟩, ⟨1027246, 1039582, 0⟩, ⟨1039582, 1040254, 128⟩, ⟨1040254, 1044974, 0⟩, ⟨1044974, 1047182, 128⟩, ⟨1047182, 1049974, 0⟩, ⟨1049974, 1062134, 128⟩, ⟨1062134, 1096070, 127⟩, ⟨1096070, 1108406, 0⟩, ⟨1108406, 1109590, 128⟩, ⟨1109590, 1113406, 0⟩, ⟨1113406, 1114590, 128⟩, ⟨1114590, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1519582, 0⟩, ⟨1519582, 1520254, 128⟩, ⟨1520254, 1537638, 127⟩, ⟨1537638, 1549974, 0⟩, ⟨1549974, 1562134, 128⟩, ⟨1562134, 2000000, 127⟩] }
]
def ports35 : List AutoTSN.Port := [
  -- L6-SW-3-p5
  { src := 216, dst := 221, base := 0, entries := [⟨0, 3817, 127⟩, ⟨3817, 16153, 0⟩, ⟨16153, 16825, 128⟩, ⟨16825, 21153, 0⟩, ⟨21153, 21825, 128⟩, ⟨21825, 503817, 127⟩, ⟨503817, 516153, 0⟩, ⟨516153, 516825, 128⟩, ⟨516825, 521153, 0⟩, ⟨521153, 521825, 128⟩, ⟨521825, 1003817, 127⟩, ⟨1003817, 1016153, 0⟩, ⟨1016153, 1016825, 128⟩, ⟨1016825, 1021153, 0⟩, ⟨1021153, 1021825, 128⟩, ⟨1021825, 1503817, 127⟩, ⟨1503817, 1516153, 0⟩, ⟨1516153, 1516825, 128⟩, ⟨1516825, 1521153, 0⟩, ⟨1521153, 1521825, 128⟩, ⟨1521825, 2000000, 127⟩] },
  -- L6-SW-4-p3
  { src := 221, dst := 222, base := 0, entries := [⟨0, 19975, 0⟩, ⟨19975, 26695, 128⟩, ⟨26695, 396615, 127⟩, ⟨396615, 519975, 0⟩, ⟨519975, 526695, 128⟩, ⟨526695, 896615, 127⟩, ⟨896615, 1019975, 0⟩, ⟨1019975, 1026695, 128⟩, ⟨1026695, 1396615, 127⟩, ⟨1396615, 1519975, 0⟩, ⟨1519975, 1526695, 128⟩, ⟨1526695, 1896615, 127⟩, ⟨1896615, 2000000, 0⟩] },
  -- L6-SW-4-p1
  { src := 221, dst := 225, base := 0, entries := [⟨0, 24975, 0⟩, ⟨24975, 31695, 128⟩, ⟨31695, 401615, 127⟩, ⟨401615, 524975, 0⟩, ⟨524975, 531695, 128⟩, ⟨531695, 901615, 127⟩, ⟨901615, 1024975, 0⟩, ⟨1024975, 1031695, 128⟩, ⟨1031695, 1401615, 127⟩, ⟨1401615, 1524975, 0⟩, ⟨1524975, 1531695, 128⟩, ⟨1531695, 1901615, 127⟩, ⟨1901615, 2000000, 0⟩] },
  -- L6-SW-4-p7
  { src := 221, dst := 216, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 22328, 127⟩, ⟨22328, 34664, 0⟩, ⟨34664, 46824, 128⟩, ⟨46824, 91736, 127⟩, ⟨91736, 104072, 0⟩, ⟨104072, 105256, 128⟩, ⟨105256, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 515760, 0⟩, ⟨515760, 516432, 128⟩, ⟨516432, 522328, 127⟩, ⟨522328, 534664, 0⟩, ⟨534664, 546824, 128⟩, ⟨546824, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1022328, 127⟩, ⟨1022328, 1034664, 0⟩, ⟨1034664, 1046824, 128⟩, ⟨1046824, 1091736, 127⟩, ⟨1091736, 1104072, 0⟩, ⟨1104072, 1105256, 128⟩, ⟨1105256, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1515760, 0⟩, ⟨1515760, 1516432, 128⟩, ⟨1516432, 1522328, 127⟩, ⟨1522328, 1534664, 0⟩, ⟨1534664, 1546824, 128⟩, ⟨1546824, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L6-SW-5-p6
  { src := 226, dst := 228, base := 0, entries := [⟨0, 38719, 0⟩, ⟨38719, 45439, 128⟩, ⟨45439, 50288, 0⟩, ⟨50288, 57008, 128⟩, ⟨57008, 176928, 127⟩, ⟨176928, 300288, 0⟩, ⟨300288, 307008, 128⟩, ⟨307008, 426928, 127⟩, ⟨426928, 550288, 0⟩, ⟨550288, 557008, 128⟩, ⟨557008, 676928, 127⟩, ⟨676928, 800288, 0⟩, ⟨800288, 807008, 128⟩, ⟨807008, 915359, 127⟩, ⟨915359, 1038719, 0⟩, ⟨1038719, 1045439, 128⟩, ⟨1045439, 1050288, 0⟩, ⟨1050288, 1057008, 128⟩, ⟨1057008, 1176928, 127⟩, ⟨1176928, 1300288, 0⟩, ⟨1300288, 1307008, 128⟩, ⟨1307008, 1426928, 127⟩, ⟨1426928, 1550288, 0⟩, ⟨1550288, 1557008, 128⟩, ⟨1557008, 1676928, 127⟩, ⟨1676928, 1800288, 0⟩, ⟨1800288, 1807008, 128⟩, ⟨1807008, 1915359, 127⟩, ⟨1915359, 2000000, 0⟩] },
  -- L6-SW-5-p2
  { src := 226, dst := 227, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 37527, 127⟩, ⟨37527, 49863, 0⟩, ⟨49863, 52071, 128⟩, ⟨52071, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1037527, 127⟩, ⟨1037527, 1049863, 0⟩, ⟨1049863, 1052071, 128⟩, ⟨1052071, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L6-SW-5-p0
  { src := 226, dst := 231, base := 0, entries := [⟨0, 37280, 127⟩, ⟨37280, 49616, 0⟩, ⟨49616, 51824, 128⟩, ⟨51824, 581112, 127⟩, ⟨581112, 593448, 0⟩, ⟨593448, 594120, 128⟩, ⟨594120, 1037280, 127⟩, ⟨1037280, 1049616, 0⟩, ⟨1049616, 1051824, 128⟩, ⟨1051824, 1581112, 127⟩, ⟨1581112, 1593448, 0⟩, ⟨1593448, 1594120, 128⟩, ⟨1594120, 2000000, 127⟩] },
  -- L6-SW-6-p4
  { src := 231, dst := 226, base := 0, entries := [⟨0, 22561, 127⟩, ⟨22561, 34897, 0⟩, ⟨34897, 35569, 128⟩, ⟨35569, 44505, 0⟩, ⟨44505, 46713, 128⟩, ⟨46713, 1022561, 127⟩, ⟨1022561, 1034897, 0⟩, ⟨1034897, 1035569, 128⟩, ⟨1035569, 1044505, 0⟩, ⟨1044505, 1046713, 128⟩, ⟨1046713, 2000000, 127⟩] }
]
def ports36 : List AutoTSN.Port := [
  -- L6-SW-6-p0
  { src := 231, dst := 235, base := 0, entries := [⟨0, 42638, 127⟩, ⟨42638, 54974, 0⟩, ⟨54974, 57182, 128⟩, ⟨57182, 62134, 0⟩, ⟨62134, 74294, 128⟩, ⟨74294, 83910, 127⟩, ⟨83910, 96246, 0⟩, ⟨96246, 97430, 128⟩, ⟨97430, 107998, 127⟩, ⟨107998, 120334, 0⟩, ⟨120334, 122542, 128⟩, ⟨122542, 549798, 127⟩, ⟨549798, 562134, 0⟩, ⟨562134, 574294, 128⟩, ⟨574294, 584934, 127⟩, ⟨584934, 597270, 0⟩, ⟨597270, 597942, 128⟩, ⟨597942, 1042638, 127⟩, ⟨1042638, 1054974, 0⟩, ⟨1054974, 1057182, 128⟩, ⟨1057182, 1062134, 0⟩, ⟨1062134, 1074294, 128⟩, ⟨1074294, 1083910, 127⟩, ⟨1083910, 1096246, 0⟩, ⟨1096246, 1097430, 128⟩, ⟨1097430, 1549798, 127⟩, ⟨1549798, 1562134, 0⟩, ⟨1562134, 1574294, 128⟩, ⟨1574294, 1584934, 127⟩, ⟨1584934, 1597270, 0⟩, ⟨1597270, 1597942, 128⟩, ⟨1597942, 2000000, 127⟩] },
  -- L6-SW-7-p7
  { src := 235, dst := 237, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 15275, 127⟩, ⟨15275, 27611, 0⟩, ⟨27611, 29819, 128⟩, ⟨29819, 32883, 127⟩, ⟨32883, 45219, 0⟩, ⟨45219, 45891, 128⟩, ⟨45891, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1015275, 127⟩, ⟨1015275, 1027611, 0⟩, ⟨1027611, 1029819, 128⟩, ⟨1029819, 1032883, 127⟩, ⟨1032883, 1045219, 0⟩, ⟨1045219, 1045891, 128⟩, ⟨1045891, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L6-SW-7-p4
  { src := 235, dst := 231, base := 0, entries := [⟨0, 18739, 127⟩, ⟨18739, 31075, 0⟩, ⟨31075, 31747, 128⟩, ⟨31747, 39147, 0⟩, ⟨39147, 41355, 128⟩, ⟨41355, 1018739, 127⟩, ⟨1018739, 1031075, 0⟩, ⟨1031075, 1031747, 128⟩, ⟨1031747, 1039147, 0⟩, ⟨1039147, 1041355, 128⟩, ⟨1041355, 2000000, 127⟩] },
  -- L6-SW-7-p0
  { src := 235, dst := 240, base := 0, entries := [⟨0, 42996, 127⟩, ⟨42996, 55332, 0⟩, ⟨55332, 57540, 128⟩, ⟨57540, 60332, 0⟩, ⟨60332, 62540, 128⟩, ⟨62540, 67380, 0⟩, ⟨67380, 68564, 128⟩, ⟨68564, 77444, 0⟩, ⟨77444, 89604, 128⟩, ⟨89604, 100580, 0⟩, ⟨100580, 101764, 128⟩, ⟨101764, 113356, 127⟩, ⟨113356, 125692, 0⟩, ⟨125692, 127900, 128⟩, ⟨127900, 565108, 127⟩, ⟨565108, 577444, 0⟩, ⟨577444, 589604, 128⟩, ⟨589604, 601092, 0⟩, ⟨601092, 601764, 128⟩, ⟨601764, 607812, 0⟩, ⟨607812, 608484, 128⟩, ⟨608484, 1042996, 127⟩, ⟨1042996, 1055332, 0⟩, ⟨1055332, 1057540, 128⟩, ⟨1057540, 1060332, 0⟩, ⟨1060332, 1062540, 128⟩, ⟨1062540, 1067380, 0⟩, ⟨1067380, 1068564, 128⟩, ⟨1068564, 1077444, 0⟩, ⟨1077444, 1089604, 128⟩, ⟨1089604, 1100580, 0⟩, ⟨1100580, 1101764, 128⟩, ⟨1101764, 1565108, 127⟩, ⟨1565108, 1577444, 0⟩, ⟨1577444, 1589604, 128⟩, ⟨1589604, 1601092, 0⟩, ⟨1601092, 1601764, 128⟩, ⟨1601764, 1607812, 0⟩, ⟨1607812, 1608484, 128⟩, ⟨1608484, 2000000, 127⟩] },
  -- L6-SW-8-p3
  { src := 240, dst := 241, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L6-SW-8-p1
  { src := 240, dst := 243, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L6-SW-8-p0
  { src := 240, dst := 202, base := 0, entries := [⟨0, 34890, 127⟩, ⟨34890, 47226, 0⟩, ⟨47226, 47898, 128⟩, ⟨47898, 52226, 0⟩, ⟨52226, 52898, 128⟩, ⟨52898, 60690, 0⟩, ⟨60690, 62898, 128⟩, ⟨62898, 65690, 0⟩, ⟨65690, 67898, 128⟩, ⟨67898, 71714, 0⟩, ⟨71714, 72898, 128⟩, ⟨72898, 76714, 0⟩, ⟨76714, 77898, 128⟩, ⟨77898, 80418, 127⟩, ⟨80418, 92754, 0⟩, ⟨92754, 106098, 128⟩, ⟨106098, 118714, 127⟩, ⟨118714, 131050, 0⟩, ⟨131050, 133258, 128⟩, ⟨133258, 580418, 127⟩, ⟨580418, 592754, 0⟩, ⟨592754, 605586, 128⟩, ⟨605586, 611634, 0⟩, ⟨611634, 612306, 128⟩, ⟨612306, 1034890, 127⟩, ⟨1034890, 1047226, 0⟩, ⟨1047226, 1047898, 128⟩, ⟨1047898, 1052226, 0⟩, ⟨1052226, 1052898, 128⟩, ⟨1052898, 1060690, 0⟩, ⟨1060690, 1062898, 128⟩, ⟨1062898, 1065690, 0⟩, ⟨1065690, 1067898, 128⟩, ⟨1067898, 1071714, 0⟩, ⟨1071714, 1072898, 128⟩, ⟨1072898, 1076714, 0⟩, ⟨1076714, 1077898, 128⟩, ⟨1077898, 1080418, 127⟩, ⟨1080418, 1092754, 0⟩, ⟨1092754, 1106098, 128⟩, ⟨1106098, 1580418, 127⟩, ⟨1580418, 1592754, 0⟩, ⟨1592754, 1605586, 128⟩, ⟨1605586, 1611634, 0⟩, ⟨1611634, 1612306, 128⟩, ⟨1612306, 2000000, 127⟩] },
  -- L6-SW-8-p4
  { src := 240, dst := 235, base := 0, entries := [⟨0, 9917, 127⟩, ⟨9917, 22253, 0⟩, ⟨22253, 24461, 128⟩, ⟨24461, 27253, 0⟩, ⟨27253, 27925, 128⟩, ⟨27925, 33789, 0⟩, ⟨33789, 35997, 128⟩, ⟨35997, 41397, 0⟩, ⟨41397, 42069, 128⟩, ⟨42069, 1009917, 127⟩, ⟨1009917, 1022253, 0⟩, ⟨1022253, 1024461, 128⟩, ⟨1024461, 1027253, 0⟩, ⟨1027253, 1027925, 128⟩, ⟨1027925, 1033789, 0⟩, ⟨1033789, 1035997, 128⟩, ⟨1035997, 1041397, 0⟩, ⟨1041397, 1042069, 128⟩, ⟨1042069, 2000000, 127⟩] },
  -- L6-TST-6-p0
  { src := 233, dst := 231, base := 0, entries := [⟨0, 102765, 127⟩, ⟨102765, 115101, 0⟩, ⟨115101, 117309, 128⟩, ⟨117309, 2000000, 127⟩] },
  -- L7-AGV-1-p1
  { src := 250, dst := 249, base := 0, entries := [⟨0, 102417, 127⟩, ⟨102417, 114753, 0⟩, ⟨114753, 116961, 128⟩, ⟨116961, 2000000, 127⟩] }
]
def ports37 : List AutoTSN.Port := [
  -- L7-CAM-1-p1
  { src := 252, dst := 249, base := 0, entries := [⟨0, 41193, 127⟩, ⟨41193, 53529, 0⟩, ⟨53529, 55737, 128⟩, ⟨55737, 1041193, 127⟩, ⟨1041193, 1053529, 0⟩, ⟨1053529, 1055737, 128⟩, ⟨1055737, 2000000, 127⟩] },
  -- L7-CAM-2-p1
  { src := 254, dst := 253, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L7-CAM-3-p1
  { src := 260, dst := 258, base := 0, entries := [⟨0, 76701, 127⟩, ⟨76701, 89037, 0⟩, ⟨89037, 91245, 128⟩, ⟨91245, 1076701, 127⟩, ⟨1076701, 1089037, 0⟩, ⟨1089037, 1091245, 128⟩, ⟨1091245, 2000000, 127⟩] },
  -- L7-CAM-4-p0
  { src := 264, dst := 262, base := 0, entries := [⟨0, 5575, 0⟩, ⟨5575, 17735, 128⟩, ⟨17735, 493239, 127⟩, ⟨493239, 505575, 0⟩, ⟨505575, 517735, 128⟩, ⟨517735, 993239, 127⟩, ⟨993239, 1005575, 0⟩, ⟨1005575, 1017735, 128⟩, ⟨1017735, 1493239, 127⟩, ⟨1493239, 1505575, 0⟩, ⟨1505575, 1517735, 128⟩, ⟨1517735, 1993239, 127⟩, ⟨1993239, 2000000, 0⟩] },
  -- L7-CAM-5-p0
  { src := 268, dst := 267, base := 0, entries := [⟨0, 5399, 127⟩, ⟨5399, 17735, 0⟩, ⟨17735, 29895, 128⟩, ⟨29895, 505399, 127⟩, ⟨505399, 517735, 0⟩, ⟨517735, 529895, 128⟩, ⟨529895, 1005399, 127⟩, ⟨1005399, 1017735, 0⟩, ⟨1017735, 1029895, 128⟩, ⟨1029895, 1505399, 127⟩, ⟨1505399, 1517735, 0⟩, ⟨1517735, 1529895, 128⟩, ⟨1529895, 2000000, 127⟩] },
  -- L7-CAM-6-p0
  { src := 272, dst := 271, base := 0, entries := [⟨0, 7909, 0⟩, ⟨7909, 20069, 128⟩, ⟨20069, 495573, 127⟩, ⟨495573, 507909, 0⟩, ⟨507909, 520069, 128⟩, ⟨520069, 995573, 127⟩, ⟨995573, 1007909, 0⟩, ⟨1007909, 1020069, 128⟩, ⟨1020069, 1495573, 127⟩, ⟨1495573, 1507909, 0⟩, ⟨1507909, 1520069, 128⟩, ⟨1520069, 1995573, 127⟩, ⟨1995573, 2000000, 0⟩] },
  -- L7-CAM-7-p0
  { src := 276, dst := 275, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L7-DRV-4A-p1
  { src := 263, dst := 262, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L7-DRV-4B-p1
  { src := 266, dst := 262, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 382640, 127⟩, ⟨382640, 506000, 0⟩, ⟨506000, 512720, 128⟩, ⟨512720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1382640, 127⟩, ⟨1382640, 1506000, 0⟩, ⟨1506000, 1512720, 128⟩, ⟨1512720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L7-DRV-8A-p0
  { src := 281, dst := 280, base := 0, entries := [⟨0, 432754, 127⟩, ⟨432754, 556114, 0⟩, ⟨556114, 562834, 128⟩, ⟨562834, 1432754, 127⟩, ⟨1432754, 1556114, 0⟩, ⟨1556114, 1562834, 128⟩, ⟨1562834, 2000000, 127⟩] },
  -- L7-DRV-8B-p0
  { src := 283, dst := 280, base := 0, entries := [⟨0, 457890, 127⟩, ⟨457890, 581250, 0⟩, ⟨581250, 587970, 128⟩, ⟨587970, 1457890, 127⟩, ⟨1457890, 1581250, 0⟩, ⟨1581250, 1587970, 128⟩, ⟨1587970, 2000000, 127⟩] },
  -- L7-EDGE-p0
  { src := 248, dst := 244, base := 0, entries := [⟨0, 112785, 127⟩, ⟨112785, 125121, 0⟩, ⟨125121, 135489, 128⟩, ⟨135489, 2000000, 127⟩] },
  -- L7-HMI-p1
  { src := 247, dst := 244, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L7-IO-1-p1
  { src := 251, dst := 249, base := 0, entries := [⟨0, 34906, 0⟩, ⟨34906, 46746, 128⟩, ⟨46746, 911546, 127⟩, ⟨911546, 1034906, 0⟩, ⟨1034906, 1046746, 128⟩, ⟨1046746, 1911546, 127⟩, ⟨1911546, 2000000, 0⟩] },
  -- L7-IO-2-p1
  { src := 256, dst := 253, base := 0, entries := [⟨0, 25572, 0⟩, ⟨25572, 37412, 128⟩, ⟨37412, 902212, 127⟩, ⟨902212, 1025572, 0⟩, ⟨1025572, 1037412, 128⟩, ⟨1037412, 1902212, 127⟩, ⟨1902212, 2000000, 0⟩] },
  -- L7-IO-3-p1
  { src := 261, dst := 258, base := 0, entries := [⟨0, 431942, 127⟩, ⟨431942, 555302, 0⟩, ⟨555302, 567142, 128⟩, ⟨567142, 1431942, 127⟩, ⟨1431942, 1555302, 0⟩, ⟨1555302, 1567142, 128⟩, ⟨1567142, 2000000, 127⟩] },
  -- L7-IO-4-p0
  { src := 265, dst := 262, base := 0, entries := [⟨0, 50968, 0⟩, ⟨50968, 62808, 128⟩, ⟨62808, 927608, 127⟩, ⟨927608, 1050968, 0⟩, ⟨1050968, 1062808, 128⟩, ⟨1062808, 1927608, 127⟩, ⟨1927608, 2000000, 0⟩] },
  -- L7-IO-5-p0
  { src := 270, dst := 267, base := 0, entries := [⟨0, 63128, 0⟩, ⟨63128, 74968, 128⟩, ⟨74968, 939768, 127⟩, ⟨939768, 1063128, 0⟩, ⟨1063128, 1074968, 128⟩, ⟨1074968, 1939768, 127⟩, ⟨1939768, 2000000, 0⟩] },
  -- L7-IO-6-p0
  { src := 274, dst := 271, base := 0, entries := [⟨0, 72462, 0⟩, ⟨72462, 84302, 128⟩, ⟨84302, 949102, 127⟩, ⟨949102, 1072462, 0⟩, ⟨1072462, 1084302, 128⟩, ⟨1084302, 1949102, 127⟩, ⟨1949102, 2000000, 0⟩] },
  -- L7-IO-7-p0
  { src := 278, dst := 275, base := 0, entries := [⟨0, 81796, 0⟩, ⟨81796, 93636, 128⟩, ⟨93636, 958436, 127⟩, ⟨958436, 1081796, 0⟩, ⟨1081796, 1093636, 128⟩, ⟨1093636, 1958436, 127⟩, ⟨1958436, 2000000, 0⟩] },
  -- L7-IO-8-p0
  { src := 282, dst := 280, base := 0, entries := [⟨0, 50994, 0⟩, ⟨50994, 62834, 128⟩, ⟨62834, 927634, 127⟩, ⟨927634, 1050994, 0⟩, ⟨1050994, 1062834, 128⟩, ⟨1062834, 1927634, 127⟩, ⟨1927634, 2000000, 0⟩] },
  -- L7-LC-2-p1
  { src := 257, dst := 253, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] }
]
def ports38 : List AutoTSN.Port := [
  -- L7-LC-7-p0
  { src := 279, dst := 275, base := 0, entries := [⟨0, 7720, 0⟩, ⟨7720, 14440, 128⟩, ⟨14440, 884360, 127⟩, ⟨884360, 1007720, 0⟩, ⟨1007720, 1014440, 128⟩, ⟨1014440, 1884360, 127⟩, ⟨1884360, 2000000, 0⟩] },
  -- L7-PLC-p2
  { src := 245, dst := 244, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 9464, 0⟩, ⟨9464, 18136, 128⟩, ⟨18136, 20488, 0⟩, ⟨20488, 24744, 128⟩, ⟨24744, 27536, 0⟩, ⟨27536, 42160, 128⟩, ⟨42160, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 503880, 128⟩, ⟨503880, 506000, 0⟩, ⟨506000, 506672, 128⟩, ⟨506672, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1009464, 0⟩, ⟨1009464, 1013880, 128⟩, ⟨1013880, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1503880, 128⟩, ⟨1503880, 1506000, 0⟩, ⟨1506000, 1506672, 128⟩, ⟨1506672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L7-RC-2-p0
  { src := 255, dst := 253, base := 0, entries := [⟨0, 10835, 127⟩, ⟨10835, 23171, 0⟩, ⟨23171, 25379, 128⟩, ⟨25379, 1010835, 127⟩, ⟨1010835, 1023171, 0⟩, ⟨1023171, 1025379, 128⟩, ⟨1025379, 2000000, 127⟩] },
  -- L7-RC-7-p0
  { src := 277, dst := 275, base := 0, entries := [⟨0, 15835, 127⟩, ⟨15835, 28171, 0⟩, ⟨28171, 30379, 128⟩, ⟨30379, 1015835, 127⟩, ⟨1015835, 1028171, 0⟩, ⟨1028171, 1030379, 128⟩, ⟨1030379, 2000000, 127⟩] },
  -- L7-SPLC-p0
  { src := 246, dst := 244, base := 0, entries := [⟨0, 13024, 0⟩, ⟨13024, 26464, 128⟩, ⟨26464, 889664, 127⟩, ⟨889664, 1013024, 0⟩, ⟨1013024, 1026464, 128⟩, ⟨1026464, 1889664, 127⟩, ⟨1889664, 2000000, 0⟩] },
  -- L7-SW-0-p5
  { src := 244, dst := 329, base := 0, entries := [⟨0, 35781, 127⟩, ⟨35781, 37015, 0⟩, ⟨37015, 37441, 128⟩, ⟨37441, 137270, 127⟩, ⟨137270, 138504, 0⟩, ⟨138504, 139320, 128⟩, ⟨139320, 505661, 127⟩, ⟨505661, 506895, 0⟩, ⟨506895, 507116, 128⟩, ⟨507116, 1505661, 127⟩, ⟨1505661, 1506895, 0⟩, ⟨1506895, 1507116, 128⟩, ⟨1507116, 2000000, 127⟩] },
  -- L7-SW-0-p6
  { src := 244, dst := 248, base := 0, entries := [⟨0, 8815, 127⟩, ⟨8815, 21151, 0⟩, ⟨21151, 25407, 128⟩, ⟨25407, 56688, 127⟩, ⟨56688, 69024, 0⟩, ⟨69024, 81184, 128⟩, ⟨81184, 82000, 0⟩, ⟨82000, 106320, 128⟩, ⟨106320, 556688, 127⟩, ⟨556688, 569024, 0⟩, ⟨569024, 581184, 128⟩, ⟨581184, 582000, 0⟩, ⟨582000, 606320, 128⟩, ⟨606320, 1056688, 127⟩, ⟨1056688, 1069024, 0⟩, ⟨1069024, 1081184, 128⟩, ⟨1081184, 1082000, 0⟩, ⟨1082000, 1106320, 128⟩, ⟨1106320, 1556688, 127⟩, ⟨1556688, 1569024, 0⟩, ⟨1569024, 1581184, 128⟩, ⟨1581184, 1582000, 0⟩, ⟨1582000, 1606320, 128⟩, ⟨1606320, 2000000, 127⟩] },
  -- L7-SW-0-p4
  { src := 244, dst := 247, base := 0, entries := [⟨0, 32839, 127⟩, ⟨32839, 45175, 0⟩, ⟨45175, 53335, 128⟩, ⟨53335, 2000000, 127⟩] }
]
def ports39 : List AutoTSN.Port := [
  -- L7-SW-0-p1
  { src := 244, dst := 245, base := 0, entries := [⟨0, 5234, 0⟩, ⟨5234, 6418, 128⟩, ⟨6418, 17630, 0⟩, ⟨17630, 19838, 128⟩, ⟨19838, 26048, 0⟩, ⟨26048, 26720, 128⟩, ⟨26720, 31048, 0⟩, ⟨31048, 31720, 128⟩, ⟨31720, 39120, 0⟩, ⟨39120, 41328, 128⟩, ⟨41328, 44120, 0⟩, ⟨44120, 46328, 128⟩, ⟨46328, 49120, 0⟩, ⟨49120, 50304, 128⟩, ⟨50304, 54120, 0⟩, ⟨54120, 55304, 128⟩, ⟨55304, 64120, 0⟩, ⟨64120, 66328, 128⟩, ⟨66328, 70208, 0⟩, ⟨70208, 71392, 128⟩, ⟨71392, 75208, 0⟩, ⟨75208, 77416, 128⟩, ⟨77416, 83184, 0⟩, ⟨83184, 84368, 128⟩, ⟨84368, 95344, 0⟩, ⟨95344, 96528, 128⟩, ⟨96528, 100344, 0⟩, ⟨100344, 101528, 128⟩, ⟨101528, 105344, 0⟩, ⟨105344, 106528, 128⟩, ⟨106528, 110344, 0⟩, ⟨110344, 112552, 128⟩, ⟨112552, 115344, 0⟩, ⟨115344, 117552, 128⟩, ⟨117552, 120344, 0⟩, ⟨120344, 122552, 128⟩, ⟨122552, 125344, 0⟩, ⟨125344, 127552, 128⟩, ⟨127552, 130344, 0⟩, ⟨130344, 132552, 128⟩, ⟨132552, 513712, 127⟩, ⟨513712, 526048, 0⟩, ⟨526048, 526720, 128⟩, ⟨526720, 531048, 0⟩, ⟨531048, 531720, 128⟩, ⟨531720, 557360, 127⟩, ⟨557360, 569696, 0⟩, ⟨569696, 570368, 128⟩, ⟨570368, 570848, 127⟩, ⟨570848, 583184, 0⟩, ⟨583184, 584368, 128⟩, ⟨584368, 594832, 0⟩, ⟨594832, 595504, 128⟩, ⟨595504, 1005294, 127⟩, ⟨1005294, 1017630, 0⟩, ⟨1017630, 1019838, 128⟩, ⟨1019838, 1026048, 0⟩, ⟨1026048, 1026720, 128⟩, ⟨1026720, 1031048, 0⟩, ⟨1031048, 1031720, 128⟩, ⟨1031720, 1039120, 0⟩, ⟨1039120, 1041328, 128⟩, ⟨1041328, 1044120, 0⟩, ⟨1044120, 1046328, 128⟩, ⟨1046328, 1049120, 0⟩, ⟨1049120, 1050304, 128⟩, ⟨1050304, 1054120, 0⟩, ⟨1054120, 1055304, 128⟩, ⟨1055304, 1064120, 0⟩, ⟨1064120, 1066328, 128⟩, ⟨1066328, 1070208, 0⟩, ⟨1070208, 1071392, 128⟩, ⟨1071392, 1083184, 0⟩, ⟨1083184, 1084368, 128⟩, ⟨1084368, 1095344, 0⟩, ⟨1095344, 1096528, 128⟩, ⟨1096528, 1100344, 0⟩, ⟨1100344, 1101528, 128⟩, ⟨1101528, 1105344, 0⟩, ⟨1105344, 1106528, 128⟩, ⟨1106528, 1110344, 0⟩, ⟨1110344, 1112552, 128⟩, ⟨1112552, 1513712, 127⟩, ⟨1513712, 1526048, 0⟩, ⟨1526048, 1526720, 128⟩, ⟨1526720, 1531048, 0⟩, ⟨1531048, 1531720, 128⟩, ⟨1531720, 1557360, 127⟩, ⟨1557360, 1569696, 0⟩, ⟨1569696, 1570368, 128⟩, ⟨1570368, 1570848, 127⟩, ⟨1570848, 1583184, 0⟩, ⟨1583184, 1584368, 128⟩, ⟨1584368, 1594832, 0⟩, ⟨1594832, 1595504, 128⟩, ⟨1595504, 1992898, 127⟩, ⟨1992898, 2000000, 0⟩] },
  -- L7-SW-0-p9
  { src := 244, dst := 246, base := 0, entries := [⟨0, 18404, 0⟩, ⟨18404, 31844, 128⟩, ⟨31844, 895044, 127⟩, ⟨895044, 1018404, 0⟩, ⟨1018404, 1031844, 128⟩, ⟨1031844, 1895044, 127⟩, ⟨1895044, 2000000, 0⟩] },
  -- L7-SW-0-p3
  { src := 244, dst := 249, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 14687, 0⟩, ⟨14687, 16895, 128⟩, ⟨16895, 22759, 0⟩, ⟨22759, 23431, 128⟩, ⟨23431, 27759, 0⟩, ⟨27759, 32015, 128⟩, ⟨32015, 32759, 0⟩, ⟨32759, 34967, 128⟩, ⟨34967, 492351, 127⟩, ⟨492351, 504687, 0⟩, ⟨504687, 505359, 128⟩, ⟨505359, 509687, 0⟩, ⟨509687, 510359, 128⟩, ⟨510359, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1014687, 0⟩, ⟨1014687, 1016895, 128⟩, ⟨1016895, 1022759, 0⟩, ⟨1022759, 1023431, 128⟩, ⟨1023431, 1492351, 127⟩, ⟨1492351, 1504687, 0⟩, ⟨1504687, 1505359, 128⟩, ⟨1505359, 1509687, 0⟩, ⟨1509687, 1510359, 128⟩, ⟨1510359, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L7-SW-0-p11
  { src := 244, dst := 280, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 16895, 0⟩, ⟨16895, 19103, 128⟩, ⟨19103, 29479, 0⟩, ⟨29479, 30151, 128⟩, ⟨30151, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1016895, 0⟩, ⟨1016895, 1019103, 128⟩, ⟨1019103, 1029479, 0⟩, ⟨1029479, 1030151, 128⟩, ⟨1030151, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] },
  -- L7-SW-1-p1
  { src := 249, dst := 250, base := 0, entries := [⟨0, 25781, 127⟩, ⟨25781, 38117, 0⟩, ⟨38117, 40325, 128⟩, ⟨40325, 2000000, 127⟩] }
]
def ports40 : List AutoTSN.Port := [
  -- L7-SW-1-p6
  { src := 249, dst := 244, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 33762, 0⟩, ⟨33762, 35970, 128⟩, ⟨35970, 44786, 0⟩, ⟨44786, 45970, 128⟩, ⟨45970, 49786, 0⟩, ⟨49786, 50970, 128⟩, ⟨50970, 58762, 0⟩, ⟨58762, 60970, 128⟩, ⟨60970, 66690, 0⟩, ⟨66690, 80034, 128⟩, ⟨80034, 92650, 127⟩, ⟨92650, 104986, 0⟩, ⟨104986, 107194, 128⟩, ⟨107194, 107650, 127⟩, ⟨107650, 119986, 0⟩, ⟨119986, 122194, 128⟩, ⟨122194, 509890, 127⟩, ⟨509890, 522226, 0⟩, ⟨522226, 522898, 128⟩, ⟨522898, 527226, 0⟩, ⟨527226, 527898, 128⟩, ⟨527898, 554354, 127⟩, ⟨554354, 566690, 0⟩, ⟨566690, 580034, 128⟩, ⟨580034, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1033762, 0⟩, ⟨1033762, 1035970, 128⟩, ⟨1035970, 1044786, 0⟩, ⟨1044786, 1045970, 128⟩, ⟨1045970, 1049786, 0⟩, ⟨1049786, 1050970, 128⟩, ⟨1050970, 1058762, 0⟩, ⟨1058762, 1060970, 128⟩, ⟨1060970, 1066690, 0⟩, ⟨1066690, 1080034, 128⟩, ⟨1080034, 1092650, 127⟩, ⟨1092650, 1104986, 0⟩, ⟨1104986, 1107194, 128⟩, ⟨1107194, 1509890, 127⟩, ⟨1509890, 1522226, 0⟩, ⟨1522226, 1522898, 128⟩, ⟨1522898, 1527226, 0⟩, ⟨1527226, 1527898, 128⟩, ⟨1527898, 1554354, 127⟩, ⟨1554354, 1566690, 0⟩, ⟨1566690, 1580034, 128⟩, ⟨1580034, 2000000, 127⟩] },
  -- L7-SW-1-p7
  { src := 249, dst := 253, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 20045, 0⟩, ⟨20045, 22253, 128⟩, ⟨22253, 26581, 0⟩, ⟨26581, 27253, 128⟩, ⟨27253, 35165, 0⟩, ⟨35165, 39421, 128⟩, ⟨39421, 496173, 127⟩, ⟨496173, 508509, 0⟩, ⟨508509, 509181, 128⟩, ⟨509181, 513509, 0⟩, ⟨513509, 514181, 128⟩, ⟨514181, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1020045, 0⟩, ⟨1020045, 1022253, 128⟩, ⟨1022253, 1026581, 0⟩, ⟨1026581, 1027253, 128⟩, ⟨1027253, 1496173, 127⟩, ⟨1496173, 1508509, 0⟩, ⟨1508509, 1509181, 128⟩, ⟨1509181, 1513509, 0⟩, ⟨1513509, 1514181, 128⟩, ⟨1514181, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L7-SW-2-p4
  { src := 253, dst := 255, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 13067, 127⟩, ⟨13067, 25403, 0⟩, ⟨25403, 27611, 128⟩, ⟨27611, 30403, 0⟩, ⟨30403, 31075, 128⟩, ⟨31075, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1013067, 127⟩, ⟨1013067, 1025403, 0⟩, ⟨1025403, 1027611, 128⟩, ⟨1027611, 1030403, 0⟩, ⟨1030403, 1031075, 128⟩, ⟨1031075, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L7-SW-2-p5
  { src := 253, dst := 249, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 30612, 128⟩, ⟨30612, 40452, 0⟩, ⟨40452, 41636, 128⟩, ⟨41636, 51380, 0⟩, ⟨51380, 63540, 128⟩, ⟨63540, 74516, 0⟩, ⟨74516, 75700, 128⟩, ⟨75700, 87292, 127⟩, ⟨87292, 99628, 0⟩, ⟨99628, 101836, 128⟩, ⟨101836, 506068, 127⟩, ⟨506068, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 523404, 0⟩, ⟨523404, 524076, 128⟩, ⟨524076, 539044, 127⟩, ⟨539044, 551380, 0⟩, ⟨551380, 563540, 128⟩, ⟨563540, 574516, 0⟩, ⟨574516, 575700, 128⟩, ⟨575700, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1030612, 128⟩, ⟨1030612, 1040452, 0⟩, ⟨1040452, 1041636, 128⟩, ⟨1041636, 1051380, 0⟩, ⟨1051380, 1063540, 128⟩, ⟨1063540, 1074516, 0⟩, ⟨1074516, 1075700, 128⟩, ⟨1075700, 1087292, 127⟩, ⟨1087292, 1099628, 0⟩, ⟨1099628, 1101836, 128⟩, ⟨1101836, 1506068, 127⟩, ⟨1506068, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1523404, 0⟩, ⟨1523404, 1524076, 128⟩, ⟨1524076, 1539044, 127⟩, ⟨1539044, 1551380, 0⟩, ⟨1551380, 1563540, 128⟩, ⟨1563540, 1574516, 0⟩, ⟨1574516, 1575700, 128⟩, ⟨1575700, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L7-SW-2-p7
  { src := 253, dst := 258, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 13003, 128⟩, ⟨13003, 17331, 0⟩, ⟨17331, 18003, 128⟩, ⟨18003, 30235, 127⟩, ⟨30235, 42571, 0⟩, ⟨42571, 46827, 128⟩, ⟨46827, 499995, 127⟩, ⟨499995, 512331, 0⟩, ⟨512331, 513003, 128⟩, ⟨513003, 517331, 0⟩, ⟨517331, 518003, 128⟩, ⟨518003, 999995, 127⟩, ⟨999995, 1012331, 0⟩, ⟨1012331, 1013003, 128⟩, ⟨1013003, 1017331, 0⟩, ⟨1017331, 1018003, 128⟩, ⟨1018003, 1499995, 127⟩, ⟨1499995, 1512331, 0⟩, ⟨1512331, 1513003, 128⟩, ⟨1513003, 1517331, 0⟩, ⟨1517331, 1518003, 128⟩, ⟨1518003, 1999995, 127⟩, ⟨1999995, 2000000, 0⟩] },
  -- L7-SW-3-p1
  { src := 258, dst := 259, base := 0, entries := [⟨0, 37641, 127⟩, ⟨37641, 49977, 0⟩, ⟨49977, 54233, 128⟩, ⟨54233, 2000000, 127⟩] }
]
def ports41 : List AutoTSN.Port := [
  -- L7-SW-3-p5
  { src := 258, dst := 253, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 23734, 127⟩, ⟨23734, 36070, 0⟩, ⟨36070, 48230, 128⟩, ⟨48230, 57846, 127⟩, ⟨57846, 70182, 0⟩, ⟨70182, 71366, 128⟩, ⟨71366, 81934, 127⟩, ⟨81934, 94270, 0⟩, ⟨94270, 96478, 128⟩, ⟨96478, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 519582, 0⟩, ⟨519582, 520254, 128⟩, ⟨520254, 523734, 127⟩, ⟨523734, 536070, 0⟩, ⟨536070, 548230, 128⟩, ⟨548230, 557846, 127⟩, ⟨557846, 570182, 0⟩, ⟨570182, 571366, 128⟩, ⟨571366, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1023734, 127⟩, ⟨1023734, 1036070, 0⟩, ⟨1036070, 1048230, 128⟩, ⟨1048230, 1057846, 127⟩, ⟨1057846, 1070182, 0⟩, ⟨1070182, 1071366, 128⟩, ⟨1071366, 1081934, 127⟩, ⟨1081934, 1094270, 0⟩, ⟨1094270, 1096478, 128⟩, ⟨1096478, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1519582, 0⟩, ⟨1519582, 1520254, 128⟩, ⟨1520254, 1523734, 127⟩, ⟨1523734, 1536070, 0⟩, ⟨1536070, 1548230, 128⟩, ⟨1548230, 1557846, 127⟩, ⟨1557846, 1570182, 0⟩, ⟨1570182, 1571366, 128⟩, ⟨1571366, 2000000, 127⟩] },
  -- L7-SW-3-p7
  { src := 258, dst := 262, base := 0, entries := [⟨0, 3817, 127⟩, ⟨3817, 16153, 0⟩, ⟨16153, 16825, 128⟩, ⟨16825, 21153, 0⟩, ⟨21153, 21825, 128⟩, ⟨21825, 503817, 127⟩, ⟨503817, 516153, 0⟩, ⟨516153, 516825, 128⟩, ⟨516825, 521153, 0⟩, ⟨521153, 521825, 128⟩, ⟨521825, 1003817, 127⟩, ⟨1003817, 1016153, 0⟩, ⟨1016153, 1016825, 128⟩, ⟨1016825, 1021153, 0⟩, ⟨1021153, 1021825, 128⟩, ⟨1021825, 1503817, 127⟩, ⟨1503817, 1516153, 0⟩, ⟨1516153, 1516825, 128⟩, ⟨1516825, 1521153, 0⟩, ⟨1521153, 1521825, 128⟩, ⟨1521825, 2000000, 127⟩] },
  -- L7-SW-4-p1
  { src := 262, dst := 263, base := 0, entries := [⟨0, 19975, 0⟩, ⟨19975, 26695, 128⟩, ⟨26695, 396615, 127⟩, ⟨396615, 519975, 0⟩, ⟨519975, 526695, 128⟩, ⟨526695, 896615, 127⟩, ⟨896615, 1019975, 0⟩, ⟨1019975, 1026695, 128⟩, ⟨1026695, 1396615, 127⟩, ⟨1396615, 1519975, 0⟩, ⟨1519975, 1526695, 128⟩, ⟨1526695, 1896615, 127⟩, ⟨1896615, 2000000, 0⟩] },
  -- L7-SW-4-p3
  { src := 262, dst := 266, base := 0, entries := [⟨0, 24975, 0⟩, ⟨24975, 31695, 128⟩, ⟨31695, 401615, 127⟩, ⟨401615, 524975, 0⟩, ⟨524975, 531695, 128⟩, ⟨531695, 901615, 127⟩, ⟨901615, 1024975, 0⟩, ⟨1024975, 1031695, 128⟩, ⟨1031695, 1401615, 127⟩, ⟨1401615, 1524975, 0⟩, ⟨1524975, 1531695, 128⟩, ⟨1531695, 1901615, 127⟩, ⟨1901615, 2000000, 0⟩] },
  -- L7-SW-4-p5
  { src := 262, dst := 258, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 20760, 0⟩, ⟨20760, 32920, 128⟩, ⟨32920, 53512, 127⟩, ⟨53512, 65848, 0⟩, ⟨65848, 67032, 128⟩, ⟨67032, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 515760, 0⟩, ⟨515760, 516432, 128⟩, ⟨516432, 520760, 0⟩, ⟨520760, 532920, 128⟩, ⟨532920, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1020760, 0⟩, ⟨1020760, 1032920, 128⟩, ⟨1032920, 1053512, 127⟩, ⟨1053512, 1065848, 0⟩, ⟨1065848, 1067032, 128⟩, ⟨1067032, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1515760, 0⟩, ⟨1515760, 1516432, 128⟩, ⟨1516432, 1520760, 0⟩, ⟨1520760, 1532920, 128⟩, ⟨1532920, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L7-SW-5-p4
  { src := 267, dst := 271, base := 0, entries := [⟨0, 20584, 127⟩, ⟨20584, 32920, 0⟩, ⟨32920, 45080, 128⟩, ⟨45080, 65672, 127⟩, ⟨65672, 78008, 0⟩, ⟨78008, 79192, 128⟩, ⟨79192, 81576, 127⟩, ⟨81576, 93912, 0⟩, ⟨93912, 96120, 128⟩, ⟨96120, 520584, 127⟩, ⟨520584, 532920, 0⟩, ⟨532920, 545080, 128⟩, ⟨545080, 1020584, 127⟩, ⟨1020584, 1032920, 0⟩, ⟨1032920, 1045080, 128⟩, ⟨1045080, 1065672, 127⟩, ⟨1065672, 1078008, 0⟩, ⟨1078008, 1079192, 128⟩, ⟨1079192, 1520584, 127⟩, ⟨1520584, 1532920, 0⟩, ⟨1532920, 1545080, 128⟩, ⟨1545080, 2000000, 127⟩] },
  -- L7-SW-6-p4
  { src := 271, dst := 275, base := 0, entries := [⟨0, 10758, 127⟩, ⟨10758, 23094, 0⟩, ⟨23094, 35254, 128⟩, ⟨35254, 35894, 127⟩, ⟨35894, 48230, 0⟩, ⟨48230, 60390, 128⟩, ⟨60390, 70006, 127⟩, ⟨70006, 82342, 0⟩, ⟨82342, 83526, 128⟩, ⟨83526, 87342, 0⟩, ⟨87342, 88526, 128⟩, ⟨88526, 99270, 0⟩, ⟨99270, 101478, 128⟩, ⟨101478, 104270, 0⟩, ⟨104270, 106478, 128⟩, ⟨106478, 510758, 127⟩, ⟨510758, 523094, 0⟩, ⟨523094, 535254, 128⟩, ⟨535254, 535894, 127⟩, ⟨535894, 548230, 0⟩, ⟨548230, 560390, 128⟩, ⟨560390, 1010758, 127⟩, ⟨1010758, 1023094, 0⟩, ⟨1023094, 1035254, 128⟩, ⟨1035254, 1035894, 127⟩, ⟨1035894, 1048230, 0⟩, ⟨1048230, 1060390, 128⟩, ⟨1060390, 1070006, 127⟩, ⟨1070006, 1082342, 0⟩, ⟨1082342, 1083526, 128⟩, ⟨1083526, 1087342, 0⟩, ⟨1087342, 1088526, 128⟩, ⟨1088526, 1510758, 127⟩, ⟨1510758, 1523094, 0⟩, ⟨1523094, 1535254, 128⟩, ⟨1535254, 1535894, 127⟩, ⟨1535894, 1548230, 0⟩, ⟨1548230, 1560390, 128⟩, ⟨1560390, 2000000, 127⟩] }
]
def ports42 : List AutoTSN.Port := [
  -- L7-SW-7-p6
  { src := 275, dst := 277, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 15275, 127⟩, ⟨15275, 27611, 0⟩, ⟨27611, 29819, 128⟩, ⟨29819, 37123, 0⟩, ⟨37123, 37795, 128⟩, ⟨37795, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1015275, 127⟩, ⟨1015275, 1027611, 0⟩, ⟨1027611, 1029819, 128⟩, ⟨1029819, 1037123, 0⟩, ⟨1037123, 1037795, 128⟩, ⟨1037795, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L7-SW-7-p4
  { src := 275, dst := 280, base := 0, entries := [⟨0, 5144, 127⟩, ⟨5144, 17480, 0⟩, ⟨17480, 18152, 128⟩, ⟨18152, 21068, 127⟩, ⟨21068, 33404, 0⟩, ⟨33404, 35612, 128⟩, ⟨35612, 38404, 0⟩, ⟨38404, 50564, 128⟩, ⟨50564, 51204, 127⟩, ⟨51204, 63540, 0⟩, ⟨63540, 75700, 128⟩, ⟨75700, 86676, 0⟩, ⟨86676, 87860, 128⟩, ⟨87860, 91676, 0⟩, ⟨91676, 92860, 128⟩, ⟨92860, 96676, 0⟩, ⟨96676, 97860, 128⟩, ⟨97860, 104628, 0⟩, ⟨104628, 106836, 128⟩, ⟨106836, 109628, 0⟩, ⟨109628, 111836, 128⟩, ⟨111836, 526068, 127⟩, ⟨526068, 538404, 0⟩, ⟨538404, 550564, 128⟩, ⟨550564, 551204, 127⟩, ⟨551204, 563540, 0⟩, ⟨563540, 575700, 128⟩, ⟨575700, 1005144, 127⟩, ⟨1005144, 1017480, 0⟩, ⟨1017480, 1018152, 128⟩, ⟨1018152, 1021068, 127⟩, ⟨1021068, 1033404, 0⟩, ⟨1033404, 1035612, 128⟩, ⟨1035612, 1038404, 0⟩, ⟨1038404, 1050564, 128⟩, ⟨1050564, 1051204, 127⟩, ⟨1051204, 1063540, 0⟩, ⟨1063540, 1075700, 128⟩, ⟨1075700, 1086676, 0⟩, ⟨1086676, 1087860, 128⟩, ⟨1087860, 1091676, 0⟩, ⟨1091676, 1092860, 128⟩, ⟨1092860, 1096676, 0⟩, ⟨1096676, 1097860, 128⟩, ⟨1097860, 1526068, 127⟩, ⟨1526068, 1538404, 0⟩, ⟨1538404, 1550564, 128⟩, ⟨1550564, 1551204, 127⟩, ⟨1551204, 1563540, 0⟩, ⟨1563540, 1575700, 128⟩, ⟨1575700, 2000000, 127⟩] },
  -- L7-SW-8-p1
  { src := 280, dst := 281, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L7-SW-8-p3
  { src := 280, dst := 283, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] },
  -- L7-SW-8-p4
  { src := 280, dst := 244, base := 0, entries := [⟨0, 8966, 127⟩, ⟨8966, 21302, 0⟩, ⟨21302, 21974, 128⟩, ⟨21974, 26426, 127⟩, ⟨26426, 38762, 0⟩, ⟨38762, 40970, 128⟩, ⟨40970, 41378, 127⟩, ⟨41378, 53714, 0⟩, ⟨53714, 67058, 128⟩, ⟨67058, 78850, 0⟩, ⟨78850, 92194, 128⟩, ⟨92194, 96010, 0⟩, ⟨96010, 97194, 128⟩, ⟨97194, 101010, 0⟩, ⟨101010, 102194, 128⟩, ⟨102194, 109986, 0⟩, ⟨109986, 112194, 128⟩, ⟨112194, 114986, 0⟩, ⟨114986, 117194, 128⟩, ⟨117194, 541378, 127⟩, ⟨541378, 553714, 0⟩, ⟨553714, 566546, 128⟩, ⟨566546, 578850, 0⟩, ⟨578850, 591682, 128⟩, ⟨591682, 1008966, 127⟩, ⟨1008966, 1021302, 0⟩, ⟨1021302, 1021974, 128⟩, ⟨1021974, 1026426, 127⟩, ⟨1026426, 1038762, 0⟩, ⟨1038762, 1040970, 128⟩, ⟨1040970, 1041378, 127⟩, ⟨1041378, 1053714, 0⟩, ⟨1053714, 1067058, 128⟩, ⟨1067058, 1078850, 0⟩, ⟨1078850, 1092194, 128⟩, ⟨1092194, 1096010, 0⟩, ⟨1096010, 1097194, 128⟩, ⟨1097194, 1101010, 0⟩, ⟨1101010, 1102194, 128⟩, ⟨1102194, 1541378, 127⟩, ⟨1541378, 1553714, 0⟩, ⟨1553714, 1566546, 128⟩, ⟨1566546, 1578850, 0⟩, ⟨1578850, 1591682, 128⟩, ⟨1591682, 2000000, 127⟩] },
  -- L7-SW-8-p0
  { src := 280, dst := 275, base := 0, entries := [⟨0, 9917, 127⟩, ⟨9917, 22253, 0⟩, ⟨22253, 24461, 128⟩, ⟨24461, 33301, 0⟩, ⟨33301, 33973, 128⟩, ⟨33973, 1009917, 127⟩, ⟨1009917, 1022253, 0⟩, ⟨1022253, 1024461, 128⟩, ⟨1024461, 1033301, 0⟩, ⟨1033301, 1033973, 128⟩, ⟨1033973, 2000000, 127⟩] },
  -- L7-TST-5-p0
  { src := 269, dst := 267, base := 0, entries := [⟨0, 76343, 127⟩, ⟨76343, 88679, 0⟩, ⟨88679, 90887, 128⟩, ⟨90887, 2000000, 127⟩] },
  -- L7-TST-6-p0
  { src := 273, dst := 271, base := 0, entries := [⟨0, 86701, 127⟩, ⟨86701, 99037, 0⟩, ⟨99037, 101245, 128⟩, ⟨101245, 2000000, 127⟩] },
  -- L8-AGV-7-p0
  { src := 316, dst := 315, base := 0, entries := [⟨0, 90323, 127⟩, ⟨90323, 102659, 0⟩, ⟨102659, 104867, 128⟩, ⟨104867, 2000000, 127⟩] },
  -- L8-CAM-2-p1
  { src := 294, dst := 293, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L8-CAM-3-p1
  { src := 300, dst := 298, base := 0, entries := [⟨0, 53941, 127⟩, ⟨53941, 66277, 0⟩, ⟨66277, 68485, 128⟩, ⟨68485, 1053941, 127⟩, ⟨1053941, 1066277, 0⟩, ⟨1066277, 1068485, 128⟩, ⟨1068485, 2000000, 127⟩] },
  -- L8-CAM-5-p0
  { src := 307, dst := 306, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L8-CAM-6-p0
  { src := 313, dst := 311, base := 0, entries := [⟨0, 58941, 127⟩, ⟨58941, 71277, 0⟩, ⟨71277, 73485, 128⟩, ⟨73485, 1058941, 127⟩, ⟨1058941, 1071277, 0⟩, ⟨1071277, 1073485, 128⟩, ⟨1073485, 2000000, 127⟩] },
  -- L8-CAM-7-p0
  { src := 318, dst := 315, base := 0, entries := [⟨0, 80323, 127⟩, ⟨80323, 92659, 0⟩, ⟨92659, 94867, 128⟩, ⟨94867, 1080323, 127⟩, ⟨1080323, 1092659, 0⟩, ⟨1092659, 1094867, 128⟩, ⟨1094867, 2000000, 127⟩] }
]
def ports43 : List AutoTSN.Port := [
  -- L8-DRV-1A-p1
  { src := 290, dst := 289, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L8-DRV-1B-p1
  { src := 292, dst := 289, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L8-DRV-4A-p1
  { src := 303, dst := 302, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- L8-DRV-4B-p1
  { src := 305, dst := 302, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- L8-DRV-8A-p0
  { src := 320, dst := 319, base := 0, entries := [⟨0, 22466, 0⟩, ⟨22466, 29186, 128⟩, ⟨29186, 899106, 127⟩, ⟨899106, 1022466, 0⟩, ⟨1022466, 1029186, 128⟩, ⟨1029186, 1899106, 127⟩, ⟨1899106, 2000000, 0⟩] },
  -- L8-DRV-8B-p0
  { src := 322, dst := 319, base := 0, entries := [⟨0, 27466, 0⟩, ⟨27466, 34186, 128⟩, ⟨34186, 904106, 127⟩, ⟨904106, 1027466, 0⟩, ⟨1027466, 1034186, 128⟩, ⟨1034186, 1904106, 127⟩, ⟨1904106, 2000000, 0⟩] },
  -- L8-EDGE-p0
  { src := 288, dst := 284, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 11368, 128⟩, ⟨11368, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L8-HMI-p1
  { src := 287, dst := 284, base := 0, entries := [⟨0, 112038, 127⟩, ⟨112038, 124374, 0⟩, ⟨124374, 125558, 128⟩, ⟨125558, 2000000, 127⟩] },
  -- L8-IO-1-p1
  { src := 291, dst := 289, base := 0, entries := [⟨0, 78370, 0⟩, ⟨78370, 90210, 128⟩, ⟨90210, 955010, 127⟩, ⟨955010, 1078370, 0⟩, ⟨1078370, 1090210, 128⟩, ⟨1090210, 1955010, 127⟩, ⟨1955010, 2000000, 0⟩] },
  -- L8-IO-2-p0
  { src := 296, dst := 293, base := 0, entries := [⟨0, 54036, 0⟩, ⟨54036, 65876, 128⟩, ⟨65876, 930676, 127⟩, ⟨930676, 1054036, 0⟩, ⟨1054036, 1065876, 128⟩, ⟨1065876, 1930676, 127⟩, ⟨1930676, 2000000, 0⟩] },
  -- L8-IO-3-p1
  { src := 301, dst := 298, base := 0, entries := [⟨0, 39702, 0⟩, ⟨39702, 51542, 128⟩, ⟨51542, 916342, 127⟩, ⟨916342, 1039702, 0⟩, ⟨1039702, 1051542, 128⟩, ⟨1051542, 1916342, 127⟩, ⟨1916342, 2000000, 0⟩] },
  -- L8-IO-4-p1
  { src := 304, dst := 302, base := 0, entries := [⟨0, 25368, 0⟩, ⟨25368, 37208, 128⟩, ⟨37208, 902008, 127⟩, ⟨902008, 1025368, 0⟩, ⟨1025368, 1037208, 128⟩, ⟨1037208, 1902008, 127⟩, ⟨1902008, 2000000, 0⟩] },
  -- L8-IO-5-p0
  { src := 309, dst := 306, base := 0, entries := [⟨0, 30368, 0⟩, ⟨30368, 42208, 128⟩, ⟨42208, 907008, 127⟩, ⟨907008, 1030368, 0⟩, ⟨1030368, 1042208, 128⟩, ⟨1042208, 1907008, 127⟩, ⟨1907008, 2000000, 0⟩] },
  -- L8-IO-6-p0
  { src := 314, dst := 311, base := 0, entries := [⟨0, 44702, 0⟩, ⟨44702, 56542, 128⟩, ⟨56542, 921342, 127⟩, ⟨921342, 1044702, 0⟩, ⟨1044702, 1056542, 128⟩, ⟨1056542, 1921342, 127⟩, ⟨1921342, 2000000, 0⟩] },
  -- L8-IO-7-p0
  { src := 317, dst := 315, base := 0, entries := [⟨0, 59036, 0⟩, ⟨59036, 70876, 128⟩, ⟨70876, 935676, 127⟩, ⟨935676, 1059036, 0⟩, ⟨1059036, 1070876, 128⟩, ⟨1070876, 1935676, 127⟩, ⟨1935676, 2000000, 0⟩] },
  -- L8-IO-8-p0
  { src := 321, dst := 319, base := 0, entries := [⟨0, 83370, 0⟩, ⟨83370, 95210, 128⟩, ⟨95210, 960010, 127⟩, ⟨960010, 1083370, 0⟩, ⟨1083370, 1095210, 128⟩, ⟨1095210, 1960010, 127⟩, ⟨1960010, 2000000, 0⟩] },
  -- L8-LC-2-p1
  { src := 297, dst := 293, base := 0, entries := [⟨0, 18644, 0⟩, ⟨18644, 25364, 128⟩, ⟨25364, 895284, 127⟩, ⟨895284, 1018644, 0⟩, ⟨1018644, 1025364, 128⟩, ⟨1025364, 1895284, 127⟩, ⟨1895284, 2000000, 0⟩] },
  -- L8-LC-5-p0
  { src := 310, dst := 306, base := 0, entries := [⟨0, 4280, 0⟩, ⟨4280, 11000, 128⟩, ⟨11000, 880920, 127⟩, ⟨880920, 1004280, 0⟩, ⟨1004280, 1011000, 128⟩, ⟨1011000, 1880920, 127⟩, ⟨1880920, 2000000, 0⟩] },
  -- L8-PLC-p1
  { src := 285, dst := 284, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 4552, 128⟩, ⟨4552, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 11000, 0⟩, ⟨11000, 13880, 128⟩, ⟨13880, 19464, 0⟩, ⟨19464, 21672, 128⟩, ⟨21672, 25768, 0⟩, ⟨25768, 30024, 128⟩, ⟨30024, 32488, 0⟩, ⟨32488, 43880, 128⟩, ⟨43880, 46786, 0⟩, ⟨46786, 59202, 128⟩, ⟨59202, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1004552, 128⟩, ⟨1004552, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1011000, 0⟩, ⟨1011000, 1013880, 128⟩, ⟨1013880, 1019464, 0⟩, ⟨1019464, 1021672, 128⟩, ⟨1021672, 1030872, 127⟩, ⟨1030872, 1043208, 0⟩, ⟨1043208, 1043880, 128⟩, ⟨1043880, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- L8-RC-2-p0
  { src := 295, dst := 293, base := 0, entries := [⟨0, 24299, 127⟩, ⟨24299, 36635, 0⟩, ⟨36635, 38843, 128⟩, ⟨38843, 1024299, 127⟩, ⟨1024299, 1036635, 0⟩, ⟨1036635, 1038843, 128⟩, ⟨1038843, 2000000, 127⟩] },
  -- L8-RC-5-p0
  { src := 308, dst := 306, base := 0, entries := [⟨0, 8583, 127⟩, ⟨8583, 20919, 0⟩, ⟨20919, 23127, 128⟩, ⟨23127, 1008583, 127⟩, ⟨1008583, 1020919, 0⟩, ⟨1020919, 1023127, 128⟩, ⟨1023127, 2000000, 127⟩] },
  -- L8-SPLC-p0
  { src := 286, dst := 284, base := 0, entries := [⟨0, 18304, 0⟩, ⟨18304, 31744, 128⟩, ⟨31744, 894944, 127⟩, ⟨894944, 1018304, 0⟩, ⟨1018304, 1031744, 128⟩, ⟨1031744, 1894944, 127⟩, ⟨1894944, 2000000, 0⟩] }
]
def ports44 : List AutoTSN.Port := [
  -- L8-SW-0-p3
  { src := 284, dst := 330, base := 0, entries := [⟨0, 6333, 127⟩, ⟨6333, 7567, 0⟩, ⟨7567, 7788, 128⟩, ⟨7788, 13149, 127⟩, ⟨13149, 14383, 0⟩, ⟨14383, 15199, 128⟩, ⟨15199, 52823, 127⟩, ⟨52823, 54057, 0⟩, ⟨54057, 54483, 128⟩, ⟨54483, 1006333, 127⟩, ⟨1006333, 1007567, 0⟩, ⟨1007567, 1007788, 128⟩, ⟨1007788, 2000000, 127⟩] },
  -- L8-SW-0-p6
  { src := 284, dst := 288, base := 0, entries := [⟨0, 33887, 127⟩, ⟨33887, 46223, 0⟩, ⟨46223, 50479, 128⟩, ⟨50479, 2000000, 127⟩] },
  -- L8-SW-0-p4
  { src := 284, dst := 287, base := 0, entries := [⟨0, 49881, 127⟩, ⟨49881, 62217, 0⟩, ⟨62217, 70377, 128⟩, ⟨70377, 2000000, 127⟩] },
  -- L8-SW-0-p0
  { src := 284, dst := 285, base := 0, entries := [⟨0, 6223, 0⟩, ⟨6223, 8431, 128⟩, ⟨8431, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 26048, 0⟩, ⟨26048, 26720, 128⟩, ⟨26720, 31048, 0⟩, ⟨31048, 31720, 128⟩, ⟨31720, 36048, 0⟩, ⟨36048, 36720, 128⟩, ⟨36720, 41048, 0⟩, ⟨41048, 41720, 128⟩, ⟨41720, 47584, 0⟩, ⟨47584, 49792, 128⟩, ⟨49792, 52584, 0⟩, ⟨52584, 54792, 128⟩, ⟨54792, 57584, 0⟩, ⟨57584, 58768, 128⟩, ⟨58768, 62584, 0⟩, ⟨62584, 63768, 128⟩, ⟨63768, 67584, 0⟩, ⟨67584, 68768, 128⟩, ⟨68768, 72584, 0⟩, ⟨72584, 73768, 128⟩, ⟨73768, 77584, 0⟩, ⟨77584, 78768, 128⟩, ⟨78768, 82584, 0⟩, ⟨82584, 83768, 128⟩, ⟨83768, 87584, 0⟩, ⟨87584, 89792, 128⟩, ⟨89792, 92584, 0⟩, ⟨92584, 94792, 128⟩, ⟨94792, 97584, 0⟩, ⟨97584, 98768, 128⟩, ⟨98768, 102584, 0⟩, ⟨102584, 103768, 128⟩, ⟨103768, 108608, 0⟩, ⟨108608, 110816, 128⟩, ⟨110816, 118608, 0⟩, ⟨118608, 120816, 128⟩, ⟨120816, 128608, 0⟩, ⟨128608, 129792, 128⟩, ⟨129792, 133836, 127⟩, ⟨133836, 146172, 0⟩, ⟨146172, 148380, 128⟩, ⟨148380, 504622, 127⟩, ⟨504622, 516958, 0⟩, ⟨516958, 519166, 128⟩, ⟨519166, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1026048, 0⟩, ⟨1026048, 1026720, 128⟩, ⟨1026720, 1031048, 0⟩, ⟨1031048, 1031720, 128⟩, ⟨1031720, 1036048, 0⟩, ⟨1036048, 1036720, 128⟩, ⟨1036720, 1041048, 0⟩, ⟨1041048, 1041720, 128⟩, ⟨1041720, 1047584, 0⟩, ⟨1047584, 1049792, 128⟩, ⟨1049792, 1052584, 0⟩, ⟨1052584, 1054792, 128⟩, ⟨1054792, 1057584, 0⟩, ⟨1057584, 1058768, 128⟩, ⟨1058768, 1062584, 0⟩, ⟨1062584, 1063768, 128⟩, ⟨1063768, 1067584, 0⟩, ⟨1067584, 1068768, 128⟩, ⟨1068768, 1072584, 0⟩, ⟨1072584, 1073768, 128⟩, ⟨1073768, 1077584, 0⟩, ⟨1077584, 1078768, 128⟩, ⟨1078768, 1082584, 0⟩, ⟨1082584, 1083768, 128⟩, ⟨1083768, 1087584, 0⟩, ⟨1087584, 1089792, 128⟩, ⟨1089792, 1092584, 0⟩, ⟨1092584, 1094792, 128⟩, ⟨1094792, 1097584, 0⟩, ⟨1097584, 1098768, 128⟩, ⟨1098768, 1102584, 0⟩, ⟨1102584, 1103768, 128⟩, ⟨1103768, 1108608, 0⟩, ⟨1108608, 1110816, 128⟩, ⟨1110816, 1504622, 127⟩, ⟨1504622, 1516958, 0⟩, ⟨1516958, 1519166, 128⟩, ⟨1519166, 1993887, 127⟩, ⟨1993887, 2000000, 0⟩] },
  -- L8-SW-0-p11
  { src := 284, dst := 286, base := 0, entries := [⟨0, 29328, 0⟩, ⟨29328, 42768, 128⟩, ⟨42768, 905968, 127⟩, ⟨905968, 1029328, 0⟩, ⟨1029328, 1042768, 128⟩, ⟨1042768, 1905968, 127⟩, ⟨1905968, 2000000, 0⟩] },
  -- L8-SW-0-p1
  { src := 284, dst := 289, base := 0, entries := [⟨0, 4687, 0⟩, ⟨4687, 5359, 128⟩, ⟨5359, 9687, 0⟩, ⟨9687, 10359, 128⟩, ⟨10359, 14687, 0⟩, ⟨14687, 15359, 128⟩, ⟨15359, 24687, 0⟩, ⟨24687, 26895, 128⟩, ⟨26895, 34759, 0⟩, ⟨34759, 35431, 128⟩, ⟨35431, 39759, 0⟩, ⟨39759, 44015, 128⟩, ⟨44015, 46895, 0⟩, ⟨46895, 47567, 128⟩, ⟨47567, 992351, 127⟩, ⟨992351, 1004687, 0⟩, ⟨1004687, 1005359, 128⟩, ⟨1005359, 1009687, 0⟩, ⟨1009687, 1010359, 128⟩, ⟨1010359, 1014687, 0⟩, ⟨1014687, 1015359, 128⟩, ⟨1015359, 1024687, 0⟩, ⟨1024687, 1026895, 128⟩, ⟨1026895, 1034759, 0⟩, ⟨1034759, 1035431, 128⟩, ⟨1035431, 1046895, 0⟩, ⟨1046895, 1047567, 128⟩, ⟨1047567, 1992351, 127⟩, ⟨1992351, 2000000, 0⟩] },
  -- L8-SW-0-p9
  { src := 284, dst := 319, base := 0, entries := [⟨0, 5359, 0⟩, ⟨5359, 6031, 128⟩, ⟨6031, 10359, 0⟩, ⟨10359, 11031, 128⟩, ⟨11031, 16895, 0⟩, ⟨16895, 19103, 128⟩, ⟨19103, 28039, 0⟩, ⟨28039, 28711, 128⟩, ⟨28711, 33039, 0⟩, ⟨33039, 37295, 128⟩, ⟨37295, 41967, 0⟩, ⟨41967, 44175, 128⟩, ⟨44175, 993023, 127⟩, ⟨993023, 1005359, 0⟩, ⟨1005359, 1006031, 128⟩, ⟨1006031, 1010359, 0⟩, ⟨1010359, 1011031, 128⟩, ⟨1011031, 1016895, 0⟩, ⟨1016895, 1019103, 128⟩, ⟨1019103, 1028039, 0⟩, ⟨1028039, 1028711, 128⟩, ⟨1028711, 1993023, 127⟩, ⟨1993023, 2000000, 0⟩] },
  -- L8-SW-1-p3
  { src := 289, dst := 290, base := 0, entries := [⟨0, 18509, 0⟩, ⟨18509, 25229, 128⟩, ⟨25229, 895149, 127⟩, ⟨895149, 1018509, 0⟩, ⟨1018509, 1025229, 128⟩, ⟨1025229, 1895149, 127⟩, ⟨1895149, 2000000, 0⟩] },
  -- L8-SW-1-p1
  { src := 289, dst := 292, base := 0, entries := [⟨0, 50717, 0⟩, ⟨50717, 57437, 128⟩, ⟨57437, 927357, 127⟩, ⟨927357, 1050717, 0⟩, ⟨1050717, 1057437, 128⟩, ⟨1057437, 1927357, 127⟩, ⟨1927357, 2000000, 0⟩] }
]
def ports45 : List AutoTSN.Port := [
  -- L8-SW-1-p2
  { src := 289, dst := 284, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 34890, 127⟩, ⟨34890, 47226, 0⟩, ⟨47226, 49434, 128⟩, ⟨49434, 53250, 0⟩, ⟨53250, 54434, 128⟩, ⟨54434, 63250, 0⟩, ⟨63250, 64434, 128⟩, ⟨64434, 73250, 0⟩, ⟨73250, 74434, 128⟩, ⟨74434, 82226, 0⟩, ⟨82226, 84434, 128⟩, ⟨84434, 93250, 0⟩, ⟨93250, 94434, 128⟩, ⟨94434, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1034890, 127⟩, ⟨1034890, 1047226, 0⟩, ⟨1047226, 1049434, 128⟩, ⟨1049434, 1053250, 0⟩, ⟨1053250, 1054434, 128⟩, ⟨1054434, 1063250, 0⟩, ⟨1063250, 1064434, 128⟩, ⟨1064434, 1073250, 0⟩, ⟨1073250, 1074434, 128⟩, ⟨1074434, 1082226, 0⟩, ⟨1082226, 1084434, 128⟩, ⟨1084434, 1093250, 0⟩, ⟨1093250, 1094434, 128⟩, ⟨1094434, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L8-SW-1-p5
  { src := 289, dst := 293, base := 0, entries := [⟨0, 8509, 0⟩, ⟨8509, 9181, 128⟩, ⟨9181, 13509, 0⟩, ⟨13509, 14181, 128⟩, ⟨14181, 17709, 127⟩, ⟨17709, 30045, 0⟩, ⟨30045, 32253, 128⟩, ⟨32253, 38581, 0⟩, ⟨38581, 39253, 128⟩, ⟨39253, 47165, 0⟩, ⟨47165, 51421, 128⟩, ⟨51421, 996173, 127⟩, ⟨996173, 1008509, 0⟩, ⟨1008509, 1009181, 128⟩, ⟨1009181, 1013509, 0⟩, ⟨1013509, 1014181, 128⟩, ⟨1014181, 1017709, 127⟩, ⟨1017709, 1030045, 0⟩, ⟨1030045, 1032253, 128⟩, ⟨1032253, 1038581, 0⟩, ⟨1038581, 1039253, 128⟩, ⟨1039253, 1996173, 127⟩, ⟨1996173, 2000000, 0⟩] },
  -- L8-SW-2-p0
  { src := 293, dst := 295, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 23067, 127⟩, ⟨23067, 35403, 0⟩, ⟨35403, 37611, 128⟩, ⟨37611, 42403, 0⟩, ⟨42403, 43075, 128⟩, ⟨43075, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1023067, 127⟩, ⟨1023067, 1035403, 0⟩, ⟨1035403, 1037611, 128⟩, ⟨1037611, 1042403, 0⟩, ⟨1042403, 1043075, 128⟩, ⟨1043075, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L8-SW-2-p7
  { src := 293, dst := 289, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 28404, 0⟩, ⟨28404, 29076, 128⟩, ⟨29076, 29532, 127⟩, ⟨29532, 41868, 0⟩, ⟨41868, 44076, 128⟩, ⟨44076, 48916, 0⟩, ⟨48916, 50100, 128⟩, ⟨50100, 58916, 0⟩, ⟨58916, 60100, 128⟩, ⟨60100, 68916, 0⟩, ⟨68916, 70100, 128⟩, ⟨70100, 76868, 0⟩, ⟨76868, 79076, 128⟩, ⟨79076, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1028404, 0⟩, ⟨1028404, 1029076, 128⟩, ⟨1029076, 1029532, 127⟩, ⟨1029532, 1041868, 0⟩, ⟨1041868, 1044076, 128⟩, ⟨1044076, 1048916, 0⟩, ⟨1048916, 1050100, 128⟩, ⟨1050100, 1058916, 0⟩, ⟨1058916, 1060100, 128⟩, ⟨1060100, 1068916, 0⟩, ⟨1068916, 1070100, 128⟩, ⟨1070100, 1076868, 0⟩, ⟨1076868, 1079076, 128⟩, ⟨1079076, 2000000, 127⟩] },
  -- L8-SW-2-p5
  { src := 293, dst := 298, base := 0, entries := [⟨0, 12331, 0⟩, ⟨12331, 13003, 128⟩, ⟨13003, 17331, 0⟩, ⟨17331, 18003, 128⟩, ⟨18003, 42235, 127⟩, ⟨42235, 54571, 0⟩, ⟨54571, 58827, 128⟩, ⟨58827, 999995, 127⟩, ⟨999995, 1012331, 0⟩, ⟨1012331, 1013003, 128⟩, ⟨1013003, 1017331, 0⟩, ⟨1017331, 1018003, 128⟩, ⟨1018003, 1999995, 127⟩, ⟨1999995, 2000000, 0⟩] },
  -- L8-SW-3-p3
  { src := 298, dst := 299, base := 0, entries := [⟨0, 49641, 127⟩, ⟨49641, 61977, 0⟩, ⟨61977, 66233, 128⟩, ⟨66233, 2000000, 127⟩] },
  -- L8-SW-3-p7
  { src := 298, dst := 293, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 32246, 127⟩, ⟨32246, 44582, 0⟩, ⟨44582, 45766, 128⟩, ⟨45766, 54582, 0⟩, ⟨54582, 55766, 128⟩, ⟨55766, 59174, 127⟩, ⟨59174, 71510, 0⟩, ⟨71510, 73718, 128⟩, ⟨73718, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1032246, 127⟩, ⟨1032246, 1044582, 0⟩, ⟨1044582, 1045766, 128⟩, ⟨1045766, 1054582, 0⟩, ⟨1054582, 1055766, 128⟩, ⟨1055766, 1059174, 127⟩, ⟨1059174, 1071510, 0⟩, ⟨1071510, 1073718, 128⟩, ⟨1073718, 2000000, 127⟩] },
  -- L8-SW-3-p5
  { src := 298, dst := 302, base := 0, entries := [⟨0, 3817, 127⟩, ⟨3817, 16153, 0⟩, ⟨16153, 16825, 128⟩, ⟨16825, 21153, 0⟩, ⟨21153, 21825, 128⟩, ⟨21825, 1003817, 127⟩, ⟨1003817, 1016153, 0⟩, ⟨1016153, 1016825, 128⟩, ⟨1016825, 1021153, 0⟩, ⟨1021153, 1021825, 128⟩, ⟨1021825, 2000000, 127⟩] },
  -- L8-SW-4-p3
  { src := 302, dst := 303, base := 0, entries := [⟨0, 19975, 0⟩, ⟨19975, 26695, 128⟩, ⟨26695, 896615, 127⟩, ⟨896615, 1019975, 0⟩, ⟨1019975, 1026695, 128⟩, ⟨1026695, 1896615, 127⟩, ⟨1896615, 2000000, 0⟩] }
]
def ports46 : List AutoTSN.Port := [
  -- L8-SW-4-p1
  { src := 302, dst := 305, base := 0, entries := [⟨0, 24975, 0⟩, ⟨24975, 31695, 128⟩, ⟨31695, 901615, 127⟩, ⟨901615, 1024975, 0⟩, ⟨1024975, 1031695, 128⟩, ⟨1031695, 1901615, 127⟩, ⟨1901615, 2000000, 0⟩] },
  -- L8-SW-4-p7
  { src := 302, dst := 298, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 27912, 127⟩, ⟨27912, 40248, 0⟩, ⟨40248, 41432, 128⟩, ⟨41432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1027912, 127⟩, ⟨1027912, 1040248, 0⟩, ⟨1040248, 1041432, 128⟩, ⟨1041432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- L8-SW-5-p7
  { src := 306, dst := 308, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 25991, 127⟩, ⟨25991, 38327, 0⟩, ⟨38327, 40535, 128⟩, ⟨40535, 43327, 0⟩, ⟨43327, 43999, 128⟩, ⟨43999, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1025991, 127⟩, ⟨1025991, 1038327, 0⟩, ⟨1038327, 1040535, 128⟩, ⟨1040535, 1043327, 0⟩, ⟨1043327, 1043999, 128⟩, ⟨1043999, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- L8-SW-5-p0
  { src := 306, dst := 311, base := 0, entries := [⟨0, 1704, 127⟩, ⟨1704, 14040, 0⟩, ⟨14040, 14712, 128⟩, ⟨14712, 26152, 0⟩, ⟨26152, 28360, 128⟩, ⟨28360, 32912, 127⟩, ⟨32912, 45248, 0⟩, ⟨45248, 46432, 128⟩, ⟨46432, 1001704, 127⟩, ⟨1001704, 1014040, 0⟩, ⟨1014040, 1014712, 128⟩, ⟨1014712, 1026152, 0⟩, ⟨1026152, 1028360, 128⟩, ⟨1028360, 1032912, 127⟩, ⟨1032912, 1045248, 0⟩, ⟨1045248, 1046432, 128⟩, ⟨1046432, 2000000, 127⟩] },
  -- L8-SW-6-p3
  { src := 311, dst := 312, base := 0, entries := [⟨0, 42921, 127⟩, ⟨42921, 55257, 0⟩, ⟨55257, 59513, 128⟩, ⟨59513, 2000000, 127⟩] },
  -- L8-SW-6-p4
  { src := 311, dst := 306, base := 0, entries := [⟨0, 20633, 127⟩, ⟨20633, 32969, 0⟩, ⟨32969, 35177, 128⟩, ⟨35177, 39505, 0⟩, ⟨39505, 40177, 128⟩, ⟨40177, 1020633, 127⟩, ⟨1020633, 1032969, 0⟩, ⟨1032969, 1035177, 128⟩, ⟨1035177, 1039505, 0⟩, ⟨1039505, 1040177, 128⟩, ⟨1040177, 2000000, 127⟩] },
  -- L8-SW-6-p0
  { src := 311, dst := 315, base := 0, entries := [⟨0, 5526, 127⟩, ⟨5526, 17862, 0⟩, ⟨17862, 18534, 128⟩, ⟨18534, 19174, 127⟩, ⟨19174, 31510, 0⟩, ⟨31510, 33718, 128⟩, ⟨33718, 37246, 127⟩, ⟨37246, 49582, 0⟩, ⟨49582, 50766, 128⟩, ⟨50766, 59582, 0⟩, ⟨59582, 60766, 128⟩, ⟨60766, 64174, 127⟩, ⟨64174, 76510, 0⟩, ⟨76510, 78718, 128⟩, ⟨78718, 1005526, 127⟩, ⟨1005526, 1017862, 0⟩, ⟨1017862, 1018534, 128⟩, ⟨1018534, 1019174, 127⟩, ⟨1019174, 1031510, 0⟩, ⟨1031510, 1033718, 128⟩, ⟨1033718, 1037246, 127⟩, ⟨1037246, 1049582, 0⟩, ⟨1049582, 1050766, 128⟩, ⟨1050766, 1059582, 0⟩, ⟨1059582, 1060766, 128⟩, ⟨1060766, 1064174, 127⟩, ⟨1064174, 1076510, 0⟩, ⟨1076510, 1078718, 128⟩, ⟨1078718, 2000000, 127⟩] },
  -- L8-SW-7-p3
  { src := 315, dst := 316, base := 0, entries := [⟨0, 40347, 127⟩, ⟨40347, 52683, 0⟩, ⟨52683, 54891, 128⟩, ⟨54891, 2000000, 127⟩] },
  -- L8-SW-7-p4
  { src := 315, dst := 311, base := 0, entries := [⟨0, 15275, 127⟩, ⟨15275, 27611, 0⟩, ⟨27611, 29819, 128⟩, ⟨29819, 35683, 0⟩, ⟨35683, 36355, 128⟩, ⟨36355, 47851, 0⟩, ⟨47851, 52107, 128⟩, ⟨52107, 1015275, 127⟩, ⟨1015275, 1027611, 0⟩, ⟨1027611, 1029819, 128⟩, ⟨1029819, 1035683, 0⟩, ⟨1035683, 1036355, 128⟩, ⟨1036355, 2000000, 127⟩] },
  -- L8-SW-7-p0
  { src := 315, dst := 319, base := 0, entries := [⟨0, 9348, 127⟩, ⟨9348, 21684, 0⟩, ⟨21684, 22356, 128⟩, ⟨22356, 24532, 127⟩, ⟨24532, 36868, 0⟩, ⟨36868, 39076, 128⟩, ⟨39076, 41580, 127⟩, ⟨41580, 53916, 0⟩, ⟨53916, 55100, 128⟩, ⟨55100, 63916, 0⟩, ⟨63916, 65100, 128⟩, ⟨65100, 73916, 0⟩, ⟨73916, 75100, 128⟩, ⟨75100, 81868, 0⟩, ⟨81868, 84076, 128⟩, ⟨84076, 85556, 127⟩, ⟨85556, 97892, 0⟩, ⟨97892, 100100, 128⟩, ⟨100100, 107892, 0⟩, ⟨107892, 110100, 128⟩, ⟨110100, 1009348, 127⟩, ⟨1009348, 1021684, 0⟩, ⟨1021684, 1022356, 128⟩, ⟨1022356, 1024532, 127⟩, ⟨1024532, 1036868, 0⟩, ⟨1036868, 1039076, 128⟩, ⟨1039076, 1041580, 127⟩, ⟨1041580, 1053916, 0⟩, ⟨1053916, 1055100, 128⟩, ⟨1055100, 1063916, 0⟩, ⟨1063916, 1065100, 128⟩, ⟨1065100, 1073916, 0⟩, ⟨1073916, 1075100, 128⟩, ⟨1075100, 1081868, 0⟩, ⟨1081868, 1084076, 128⟩, ⟨1084076, 1085556, 127⟩, ⟨1085556, 1097892, 0⟩, ⟨1097892, 1100100, 128⟩, ⟨1100100, 2000000, 127⟩] },
  -- L8-SW-8-p3
  { src := 319, dst := 320, base := 0, entries := [⟨0, 9181, 0⟩, ⟨9181, 15901, 128⟩, ⟨15901, 885821, 127⟩, ⟨885821, 1009181, 0⟩, ⟨1009181, 1015901, 128⟩, ⟨1015901, 1885821, 127⟩, ⟨1885821, 2000000, 0⟩] },
  -- L8-SW-8-p1
  { src := 319, dst := 322, base := 0, entries := [⟨0, 14181, 0⟩, ⟨14181, 20901, 128⟩, ⟨20901, 890821, 127⟩, ⟨890821, 1014181, 0⟩, ⟨1014181, 1020901, 128⟩, ⟨1020901, 1890821, 127⟩, ⟨1890821, 2000000, 0⟩] }
]
def ports47 : List AutoTSN.Port := [
  -- L8-SW-8-p0
  { src := 319, dst := 284, base := 0, entries := [⟨0, 13170, 127⟩, ⟨13170, 25506, 0⟩, ⟨25506, 26178, 128⟩, ⟨26178, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 37226, 0⟩, ⟨37226, 37898, 128⟩, ⟨37898, 42226, 0⟩, ⟨42226, 44434, 128⟩, ⟨44434, 45914, 127⟩, ⟨45914, 58250, 0⟩, ⟨58250, 59434, 128⟩, ⟨59434, 68250, 0⟩, ⟨68250, 69434, 128⟩, ⟨69434, 78250, 0⟩, ⟨78250, 79434, 128⟩, ⟨79434, 87226, 0⟩, ⟨87226, 89434, 128⟩, ⟨89434, 98250, 0⟩, ⟨98250, 99434, 128⟩, ⟨99434, 103250, 0⟩, ⟨103250, 105458, 128⟩, ⟨105458, 113250, 0⟩, ⟨113250, 115458, 128⟩, ⟨115458, 1013170, 127⟩, ⟨1013170, 1025506, 0⟩, ⟨1025506, 1026178, 128⟩, ⟨1026178, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1037226, 0⟩, ⟨1037226, 1037898, 128⟩, ⟨1037898, 1042226, 0⟩, ⟨1042226, 1044434, 128⟩, ⟨1044434, 1045914, 127⟩, ⟨1045914, 1058250, 0⟩, ⟨1058250, 1059434, 128⟩, ⟨1059434, 1068250, 0⟩, ⟨1068250, 1069434, 128⟩, ⟨1069434, 1078250, 0⟩, ⟨1078250, 1079434, 128⟩, ⟨1079434, 1087226, 0⟩, ⟨1087226, 1089434, 128⟩, ⟨1089434, 1098250, 0⟩, ⟨1098250, 1099434, 128⟩, ⟨1099434, 1103250, 0⟩, ⟨1103250, 1105458, 128⟩, ⟨1105458, 2000000, 127⟩] },
  -- L8-SW-8-p4
  { src := 319, dst := 315, base := 0, entries := [⟨0, 9917, 127⟩, ⟨9917, 22253, 0⟩, ⟨22253, 24461, 128⟩, ⟨24461, 31861, 0⟩, ⟨31861, 32533, 128⟩, ⟨32533, 40445, 0⟩, ⟨40445, 44701, 128⟩, ⟨44701, 47325, 0⟩, ⟨47325, 49533, 128⟩, ⟨49533, 1009917, 127⟩, ⟨1009917, 1022253, 0⟩, ⟨1022253, 1024461, 128⟩, ⟨1024461, 1031861, 0⟩, ⟨1031861, 1032533, 128⟩, ⟨1032533, 2000000, 127⟩] },
  -- MES-p1
  { src := 331, dst := 323, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 1663, 128⟩, ⟨1663, 56769, 127⟩, ⟨56769, 58003, 0⟩, ⟨58003, 58224, 128⟩, ⟨58224, 73623, 127⟩, ⟨73623, 74857, 0⟩, ⟨74857, 75078, 128⟩, ⟨75078, 106848, 127⟩, ⟨106848, 108082, 0⟩, ⟨108082, 108303, 128⟩, ⟨108303, 124191, 127⟩, ⟨124191, 125425, 0⟩, ⟨125425, 125867, 128⟩, ⟨125867, 1999766, 127⟩, ⟨1999766, 2000000, 0⟩] }
]
def ports : List AutoTSN.Port := ports0 ++ ports1 ++ ports2 ++ ports3 ++ ports4 ++ ports5 ++ ports6 ++ ports7 ++ ports8 ++ ports9 ++ ports10 ++ ports11 ++ ports12 ++ ports13 ++ ports14 ++ ports15 ++ ports16 ++ ports17 ++ ports18 ++ ports19 ++ ports20 ++ ports21 ++ ports22 ++ ports23 ++ ports24 ++ ports25 ++ ports26 ++ ports27 ++ ports28 ++ ports29 ++ ports30 ++ ports31 ++ ports32 ++ ports33 ++ ports34 ++ ports35 ++ ports36 ++ ports37 ++ ports38 ++ ports39 ++ ports40 ++ ports41 ++ ports42 ++ ports43 ++ ports44 ++ ports45 ++ ports46 ++ ports47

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
