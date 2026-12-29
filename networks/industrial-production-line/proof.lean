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
Network: Industrial production line
SHA-256 of the certificate inputs: d33a167f9d52fb8824d2a79c036815f134fe20c4e4fe5c55cb447e6f15d65575
Devices: 42, cables: 42, streams: 50, windows: 470. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- SW-0
  ⟨1000, 1000⟩, -- PLC-1
  ⟨1000, 1000⟩, -- SPLC
  ⟨1000, 1000⟩, -- HMI
  ⟨1000, 1000⟩, -- EDGE
  ⟨1000, 1000⟩, -- SW-1
  ⟨1000, 1000⟩, -- DRV-1A
  ⟨1000, 1000⟩, -- IO-1
  ⟨1000, 1000⟩, -- DRV-1B
  ⟨1000, 1000⟩, -- SW-2
  ⟨1000, 1000⟩, -- CAM-2
  ⟨1000, 1000⟩, -- RC-2
  ⟨1000, 1000⟩, -- IO-2
  ⟨1000, 1000⟩, -- LC-2
  ⟨1000, 1000⟩, -- SW-3
  ⟨1000, 1000⟩, -- RC-3
  ⟨1000, 1000⟩, -- WC-3
  ⟨1000, 1000⟩, -- IO-3
  ⟨1000, 1000⟩, -- SIO-3
  ⟨1000, 1000⟩, -- SW-4
  ⟨1000, 1000⟩, -- PLC-4
  ⟨1000, 1000⟩, -- DRV-4
  ⟨1000, 1000⟩, -- IO-4
  ⟨1000, 1000⟩, -- SIO-4
  ⟨1000, 1000⟩, -- SW-5
  ⟨1000, 1000⟩, -- DRV-5A
  ⟨1000, 1000⟩, -- CAM-5
  ⟨1000, 1000⟩, -- IO-5
  ⟨1000, 1000⟩, -- DRV-5B
  ⟨1000, 1000⟩, -- SW-6
  ⟨1000, 1000⟩, -- CAM-6
  ⟨1000, 1000⟩, -- TST-6
  ⟨1000, 1000⟩, -- IO-6
  ⟨1000, 1000⟩, -- SW-7
  ⟨1000, 1000⟩, -- RC-7
  ⟨1000, 1000⟩, -- CAM-7
  ⟨1000, 1000⟩, -- IO-7
  ⟨1000, 1000⟩, -- LC-7
  ⟨1000, 1000⟩, -- SW-8
  ⟨1000, 1000⟩, -- DRV-8A
  ⟨1000, 1000⟩, -- IO-8
  ⟨1000, 1000⟩ -- DRV-8B
]

def links : List AutoTSN.Link := [
  ⟨0, 5, 1000, 150⟩,
  ⟨5, 9, 1000, 150⟩,
  ⟨9, 14, 1000, 150⟩,
  ⟨14, 19, 1000, 150⟩,
  ⟨19, 24, 1000, 75⟩,
  ⟨24, 29, 1000, 150⟩,
  ⟨29, 33, 1000, 150⟩,
  ⟨33, 38, 1000, 150⟩,
  ⟨38, 0, 1000, 150⟩,
  ⟨1, 0, 1000, 10⟩,
  ⟨2, 0, 100, 10⟩,
  ⟨3, 0, 1000, 50⟩,
  ⟨4, 0, 1000, 25⟩,
  ⟨6, 5, 100, 40⟩,
  ⟨7, 5, 100, 40⟩,
  ⟨8, 5, 100, 40⟩,
  ⟨10, 9, 1000, 25⟩,
  ⟨11, 9, 1000, 25⟩,
  ⟨12, 9, 100, 40⟩,
  ⟨13, 9, 100, 40⟩,
  ⟨15, 14, 1000, 25⟩,
  ⟨16, 14, 1000, 25⟩,
  ⟨17, 14, 100, 40⟩,
  ⟨18, 14, 100, 40⟩,
  ⟨20, 19, 1000, 25⟩,
  ⟨21, 19, 100, 40⟩,
  ⟨22, 19, 100, 40⟩,
  ⟨23, 19, 100, 40⟩,
  ⟨25, 24, 100, 40⟩,
  ⟨26, 24, 1000, 25⟩,
  ⟨27, 24, 100, 40⟩,
  ⟨28, 24, 100, 40⟩,
  ⟨30, 29, 1000, 25⟩,
  ⟨31, 29, 1000, 25⟩,
  ⟨32, 29, 100, 40⟩,
  ⟨34, 33, 1000, 25⟩,
  ⟨35, 33, 1000, 25⟩,
  ⟨36, 33, 100, 40⟩,
  ⟨37, 33, 100, 40⟩,
  ⟨39, 38, 100, 40⟩,
  ⟨40, 38, 100, 40⟩,
  ⟨41, 38, 100, 40⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 5, 6] },
  -- S2
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 5, 8] },
  -- S3
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 38, 39] },
  -- S4
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [1, 0, 38, 41] },
  -- S5
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [6, 5, 0, 1] },
  -- S6
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [8, 5, 0, 1] },
  -- S7
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [39, 38, 0, 1] },
  -- S8
  { size := 64, period := 1000000, latency := 250000, jitter := 5000, within := true, route := [41, 38, 0, 1] },
  -- S9
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [1, 0, 38, 33, 29, 24, 25] },
  -- S10
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [1, 0, 38, 33, 29, 24, 28] },
  -- S11
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [25, 24, 29, 33, 38, 0, 1] },
  -- S12
  { size := 64, period := 500000, latency := 150000, jitter := 2000, within := true, route := [28, 24, 29, 33, 38, 0, 1] },
  -- S13
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [20, 19, 21] },
  -- S14
  { size := 64, period := 250000, latency := 50000, jitter := 1000, within := true, route := [21, 19, 20] },
  -- S15
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [1, 0, 5, 9, 11] },
  -- S16
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [1, 0, 5, 9, 14, 15] },
  -- S17
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [1, 0, 38, 33, 34] },
  -- S18
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [11, 9, 5, 0, 1] },
  -- S19
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [15, 14, 9, 5, 0, 1] },
  -- S20
  { size := 256, period := 1000000, latency := 300000, jitter := 10000, within := true, route := [34, 33, 38, 0, 1] },
  -- S21
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [10, 9, 11] },
  -- S22
  { size := 512, period := 1000000, latency := 300000, jitter := 50000, within := true, route := [35, 33, 34] },
  -- S23
  { size := 128, period := 1000000, latency := 200000, jitter := 5000, within := true, route := [15, 14, 16] },
  -- S24
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [26, 24, 29, 33, 38, 0, 4] },
  -- S25
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [30, 29, 33, 38, 0, 4] },
  -- S26
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [16, 14, 9, 5, 0, 4] },
  -- S27
  { size := 256, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [31, 29, 33, 38, 0, 1] },
  -- S28
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [13, 9, 5, 0, 2] },
  -- S29
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [37, 33, 38, 0, 2] },
  -- S30
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [18, 14, 9, 5, 0, 2] },
  -- S31
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [23, 19, 14, 9, 5, 0, 2] },
  -- S32
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 5, 9, 11] },
  -- S33
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 38, 33, 34] },
  -- S34
  { size := 64, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 5, 9, 14, 19, 21] },
  -- S35
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [7, 5, 0, 1] },
  -- S36
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [12, 9, 5, 0, 1] },
  -- S37
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [17, 14, 9, 5, 0, 1] },
  -- S38
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [27, 24, 29, 33, 38, 0, 1] },
  -- S39
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [32, 29, 33, 38, 0, 1] },
  -- S40
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [36, 33, 38, 0, 1] },
  -- S41
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [40, 38, 0, 1] },
  -- S42
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 5, 7] },
  -- S43
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [20, 19, 22] },
  -- S44
  { size := 128, period := 1000000, latency := 250000, jitter := 10000, within := true, route := [22, 19, 20] },
  -- S45
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [1, 0, 5, 9, 14, 19, 20] },
  -- S46
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [20, 19, 14, 9, 5, 0, 1] },
  -- S47
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 3] },
  -- S48
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [3, 0, 1] },
  -- S49
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [1, 0, 4] },
  -- S50
  { size := 512, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [20, 19, 14, 9, 5, 0, 4] }
]

def windows0 : List AutoTSN.Window := [
  ⟨20, 10, 9, 1000, 5256⟩,
  ⟨20, 10, 9, 1001000, 1005256⟩,
  ⟨23, 26, 24, 5575, 17735⟩,
  ⟨23, 26, 24, 505575, 517735⟩,
  ⟨23, 26, 24, 1005575, 1017735⟩,
  ⟨23, 26, 24, 1505575, 1517735⟩,
  ⟨24, 30, 29, 33045, 45205⟩,
  ⟨24, 30, 29, 533045, 545205⟩,
  ⟨24, 30, 29, 1033045, 1045205⟩,
  ⟨24, 30, 29, 1533045, 1545205⟩,
  ⟨21, 35, 33, 1000, 5256⟩,
  ⟨21, 35, 33, 1001000, 1005256⟩,
  ⟨4, 6, 5, 1000, 7720⟩,
  ⟨4, 6, 5, 1001000, 1007720⟩,
  ⟨5, 8, 5, 6000, 12720⟩,
  ⟨5, 8, 5, 1006000, 1012720⟩,
  ⟨13, 21, 19, 1000, 7720⟩,
  ⟨13, 21, 19, 251000, 257720⟩,
  ⟨13, 21, 19, 501000, 507720⟩,
  ⟨13, 21, 19, 751000, 757720⟩,
  ⟨13, 21, 19, 1001000, 1007720⟩,
  ⟨13, 21, 19, 1251000, 1257720⟩,
  ⟨13, 21, 19, 1501000, 1507720⟩,
  ⟨13, 21, 19, 1751000, 1757720⟩,
  ⟨10, 25, 24, 1000, 7720⟩,
  ⟨10, 25, 24, 501000, 507720⟩,
  ⟨10, 25, 24, 1001000, 1007720⟩,
  ⟨10, 25, 24, 1501000, 1507720⟩,
  ⟨11, 28, 24, 6000, 12720⟩,
  ⟨11, 28, 24, 506000, 512720⟩,
  ⟨11, 28, 24, 1006000, 1012720⟩,
  ⟨11, 28, 24, 1506000, 1512720⟩,
  ⟨6, 39, 38, 22466, 29186⟩,
  ⟨6, 39, 38, 1022466, 1029186⟩,
  ⟨7, 41, 38, 27466, 34186⟩,
  ⟨7, 41, 38, 1027466, 1034186⟩,
  ⟨47, 3, 0, 1000, 2184⟩,
  ⟨34, 7, 5, 59906, 71746⟩,
  ⟨34, 7, 5, 1059906, 1071746⟩,
  ⟨35, 12, 9, 50572, 62412⟩,
  ⟨35, 12, 9, 1050572, 1062412⟩,
  ⟨36, 17, 14, 33166, 45006⟩,
  ⟨36, 17, 14, 1033166, 1045006⟩,
  ⟨43, 22, 19, 1000, 12840⟩,
  ⟨43, 22, 19, 1001000, 1012840⟩,
  ⟨37, 27, 24, 63128, 74968⟩,
  ⟨37, 27, 24, 1063128, 1074968⟩,
  ⟨38, 32, 29, 72462, 84302⟩,
  ⟨38, 32, 29, 1072462, 1084302⟩,
  ⟨39, 36, 33, 81796, 93636⟩,
  ⟨39, 36, 33, 1081796, 1093636⟩,
  ⟨40, 40, 38, 91130, 102970⟩,
  ⟨40, 40, 38, 1091130, 1102970⟩,
  ⟨27, 13, 9, 37108, 43828⟩,
  ⟨27, 13, 9, 1037108, 1043828⟩,
  ⟨28, 37, 33, 30388, 37108⟩,
  ⟨28, 37, 33, 1030388, 1037108⟩,
  ⟨8, 1, 0, 1000, 1672⟩,
  ⟨0, 1, 0, 1672, 2344⟩,
  ⟨9, 1, 0, 6000, 6672⟩,
  ⟨1, 1, 0, 6672, 7344⟩,
  ⟨2, 1, 0, 11000, 11672⟩,
  ⟨15, 1, 0, 11672, 13880⟩,
  ⟨3, 1, 0, 16000, 16672⟩,
  ⟨14, 1, 0, 16672, 18880⟩,
  ⟨16, 1, 0, 19464, 21672⟩,
  ⟨48, 1, 0, 21672, 25928⟩,
  ⟨44, 1, 0, 28208, 30416⟩,
  ⟨41, 1, 0, 34232, 35416⟩,
  ⟨46, 1, 0, 35416, 43576⟩,
  ⟨8, 1, 0, 501000, 501672⟩,
  ⟨9, 1, 0, 506000, 506672⟩,
  ⟨8, 1, 0, 1001000, 1001672⟩,
  ⟨0, 1, 0, 1001672, 1002344⟩,
  ⟨9, 1, 0, 1006000, 1006672⟩,
  ⟨1, 1, 0, 1006672, 1007344⟩,
  ⟨2, 1, 0, 1011000, 1011672⟩,
  ⟨15, 1, 0, 1011672, 1013880⟩,
  ⟨3, 1, 0, 1016000, 1016672⟩,
  ⟨14, 1, 0, 1016672, 1018880⟩,
  ⟨16, 1, 0, 1019464, 1021672⟩,
  ⟨44, 1, 0, 1028208, 1030416⟩,
  ⟨41, 1, 0, 1034232, 1035416⟩,
  ⟨8, 1, 0, 1501000, 1501672⟩,
  ⟨9, 1, 0, 1506000, 1506672⟩,
  ⟨12, 20, 19, 1000, 1672⟩,
  ⟨42, 20, 19, 1672, 2856⟩,
  ⟨45, 20, 19, 42455, 44663⟩,
  ⟨49, 20, 19, 69415, 73671⟩,
  ⟨12, 20, 19, 251000, 251672⟩,
  ⟨12, 20, 19, 501000, 501672⟩,
  ⟨12, 20, 19, 751000, 751672⟩,
  ⟨12, 20, 19, 1001000, 1001672⟩,
  ⟨42, 20, 19, 1001672, 1002856⟩,
  ⟨45, 20, 19, 1042455, 1044663⟩,
  ⟨12, 20, 19, 1251000, 1251672⟩,
  ⟨12, 20, 19, 1501000, 1501672⟩,
  ⟨12, 20, 19, 1751000, 1751672⟩,
  ⟨17, 11, 9, 35099, 37307⟩,
  ⟨17, 11, 9, 1035099, 1037307⟩,
  ⟨18, 15, 14, 24741, 26949⟩,
  ⟨22, 15, 14, 26949, 28133⟩,
  ⟨18, 15, 14, 1024741, 1026949⟩,
  ⟨22, 15, 14, 1026949, 1028133⟩,
  ⟨19, 34, 33, 40099, 42307⟩,
  ⟨19, 34, 33, 1040099, 1042307⟩,
  ⟨29, 18, 14, 11542, 18262⟩,
  ⟨29, 18, 14, 1011542, 1018262⟩,
  ⟨30, 23, 19, 1000, 7720⟩,
  ⟨30, 23, 19, 1001000, 1007720⟩,
  ⟨33, 2, 0, 18696, 25416⟩,
  ⟨32, 2, 0, 25416, 32136⟩,
  ⟨31, 2, 0, 33696, 40416⟩,
  ⟨33, 2, 0, 1018696, 1025416⟩,
  ⟨32, 2, 0, 1025416, 1032136⟩,
  ⟨31, 2, 0, 1033696, 1040416⟩,
  ⟨48, 0, 4, 28938, 33194⟩,
  ⟨23, 0, 4, 82000, 94160⟩,
  ⟨24, 0, 4, 94160, 106320⟩,
  ⟨49, 0, 4, 106320, 110576⟩,
  ⟨25, 0, 4, 111320, 115576⟩,
  ⟨23, 0, 4, 582000, 594160⟩,
  ⟨24, 0, 4, 594160, 606320⟩,
  ⟨23, 0, 4, 1082000, 1094160⟩,
  ⟨24, 0, 4, 1094160, 1106320⟩,
  ⟨23, 0, 4, 1582000, 1594160⟩,
  ⟨24, 0, 4, 1594160, 1606320⟩,
  ⟨46, 0, 3, 46586, 54746⟩,
  ⟨47, 0, 1, 5234, 6418⟩,
  ⟨4, 0, 1, 14582, 15254⟩,
  ⟨5, 0, 1, 19582, 20254⟩,
  ⟨10, 0, 1, 26048, 26720⟩,
  ⟨11, 0, 1, 31048, 31720⟩,
  ⟨6, 0, 1, 36048, 36720⟩,
  ⟨7, 0, 1, 41048, 41720⟩,
  ⟨18, 0, 1, 46048, 48256⟩,
  ⟨17, 0, 1, 51048, 53256⟩,
  ⟨19, 0, 1, 56048, 58256⟩,
  ⟨36, 0, 1, 61048, 62232⟩,
  ⟨45, 0, 1, 69120, 71328⟩,
  ⟨35, 0, 1, 74120, 75304⟩,
  ⟨34, 0, 1, 79120, 80304⟩,
  ⟨37, 0, 1, 95344, 96528⟩,
  ⟨38, 0, 1, 100344, 101528⟩,
  ⟨39, 0, 1, 105344, 106528⟩,
  ⟨40, 0, 1, 110344, 111528⟩,
  ⟨26, 0, 1, 116368, 118576⟩,
  ⟨10, 0, 1, 526048, 526720⟩,
  ⟨11, 0, 1, 531048, 531720⟩,
  ⟨4, 0, 1, 1014582, 1015254⟩,
  ⟨5, 0, 1, 1019582, 1020254⟩,
  ⟨10, 0, 1, 1026048, 1026720⟩,
  ⟨11, 0, 1, 1031048, 1031720⟩,
  ⟨6, 0, 1, 1036048, 1036720⟩,
  ⟨7, 0, 1, 1041048, 1041720⟩,
  ⟨18, 0, 1, 1046048, 1048256⟩,
  ⟨17, 0, 1, 1051048, 1053256⟩,
  ⟨19, 0, 1, 1056048, 1058256⟩,
  ⟨36, 0, 1, 1061048, 1062232⟩,
  ⟨45, 0, 1, 1069120, 1071328⟩,
  ⟨35, 0, 1, 1074120, 1075304⟩,
  ⟨34, 0, 1, 1079120, 1080304⟩,
  ⟨37, 0, 1, 1095344, 1096528⟩,
  ⟨38, 0, 1, 1100344, 1101528⟩,
  ⟨39, 0, 1, 1105344, 1106528⟩,
  ⟨40, 0, 1, 1110344, 1111528⟩,
  ⟨10, 0, 1, 1526048, 1526720⟩,
  ⟨11, 0, 1, 1531048, 1531720⟩,
  ⟨30, 0, 2, 26048, 32768⟩,
  ⟨29, 0, 2, 32768, 39488⟩,
  ⟨28, 0, 2, 47792, 54512⟩,
  ⟨27, 0, 2, 54512, 61232⟩,
  ⟨30, 0, 2, 1026048, 1032768⟩,
  ⟨29, 0, 2, 1032768, 1039488⟩,
  ⟨28, 0, 2, 1047792, 1054512⟩,
  ⟨27, 0, 2, 1054512, 1061232⟩,
  ⟨0, 0, 5, 5354, 6026⟩,
  ⟨1, 0, 5, 10354, 11026⟩,
  ⟨15, 0, 5, 16890, 19098⟩,
  ⟨14, 0, 5, 21890, 24098⟩,
  ⟨33, 0, 5, 28426, 29098⟩,
  ⟨44, 0, 5, 33426, 35634⟩,
  ⟨41, 0, 5, 38426, 39610⟩,
  ⟨31, 0, 5, 43426, 44098⟩,
  ⟨0, 0, 5, 1005354, 1006026⟩,
  ⟨1, 0, 5, 1010354, 1011026⟩,
  ⟨15, 0, 5, 1016890, 1019098⟩,
  ⟨14, 0, 5, 1021890, 1024098⟩,
  ⟨33, 0, 5, 1028426, 1029098⟩,
  ⟨44, 0, 5, 1033426, 1035634⟩,
  ⟨41, 0, 5, 1038426, 1039610⟩,
  ⟨31, 0, 5, 1043426, 1044098⟩,
  ⟨8, 0, 38, 4682, 5354⟩,
  ⟨9, 0, 38, 9682, 10354⟩,
  ⟨2, 0, 38, 14682, 15354⟩,
  ⟨3, 0, 38, 19682, 20354⟩,
  ⟨16, 0, 38, 24682, 26890⟩,
  ⟨32, 0, 38, 35146, 35818⟩,
  ⟨8, 0, 38, 504682, 505354⟩,
  ⟨9, 0, 38, 509682, 510354⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨8, 0, 38, 1004682, 1005354⟩,
  ⟨9, 0, 38, 1009682, 1010354⟩,
  ⟨2, 0, 38, 1014682, 1015354⟩,
  ⟨3, 0, 38, 1019682, 1020354⟩,
  ⟨16, 0, 38, 1024682, 1026890⟩,
  ⟨32, 0, 38, 1035146, 1035818⟩,
  ⟨8, 0, 38, 1504682, 1505354⟩,
  ⟨9, 0, 38, 1509682, 1510354⟩,
  ⟨0, 5, 6, 9176, 15896⟩,
  ⟨0, 5, 6, 1009176, 1015896⟩,
  ⟨1, 5, 8, 14176, 20896⟩,
  ⟨1, 5, 8, 1014176, 1020896⟩,
  ⟨41, 5, 7, 42760, 54600⟩,
  ⟨41, 5, 7, 1042760, 1054600⟩,
  ⟨4, 5, 0, 10760, 11432⟩,
  ⟨5, 5, 0, 15760, 16432⟩,
  ⟨30, 5, 0, 22226, 22898⟩,
  ⟨29, 5, 0, 28946, 29618⟩,
  ⟨18, 5, 0, 40690, 42898⟩,
  ⟨17, 5, 0, 45690, 47898⟩,
  ⟨27, 5, 0, 50690, 51362⟩,
  ⟨36, 5, 0, 56714, 57898⟩,
  ⟨45, 5, 0, 63762, 65970⟩,
  ⟨35, 5, 0, 69786, 70970⟩,
  ⟨34, 5, 0, 74786, 75970⟩,
  ⟨49, 5, 0, 98914, 103170⟩,
  ⟨25, 5, 0, 103914, 108170⟩,
  ⟨4, 5, 0, 1010760, 1011432⟩,
  ⟨5, 5, 0, 1015760, 1016432⟩,
  ⟨30, 5, 0, 1022226, 1022898⟩,
  ⟨29, 5, 0, 1028946, 1029618⟩,
  ⟨18, 5, 0, 1040690, 1042898⟩,
  ⟨17, 5, 0, 1045690, 1047898⟩,
  ⟨27, 5, 0, 1050690, 1051362⟩,
  ⟨36, 5, 0, 1056714, 1057898⟩,
  ⟨45, 5, 0, 1063762, 1065970⟩,
  ⟨35, 5, 0, 1069786, 1070970⟩,
  ⟨34, 5, 0, 1074786, 1075970⟩,
  ⟨15, 5, 9, 22248, 24456⟩,
  ⟨14, 5, 9, 27248, 29456⟩,
  ⟨33, 5, 9, 32248, 32920⟩,
  ⟨44, 5, 9, 38784, 40992⟩,
  ⟨31, 5, 9, 47248, 47920⟩,
  ⟨15, 5, 9, 1022248, 1024456⟩,
  ⟨14, 5, 9, 1027248, 1029456⟩,
  ⟨33, 5, 9, 1032248, 1032920⟩,
  ⟨44, 5, 9, 1038784, 1040992⟩,
  ⟨31, 5, 9, 1047248, 1047920⟩,
  ⟨20, 9, 11, 8281, 12537⟩,
  ⟨14, 9, 11, 32606, 34814⟩,
  ⟨31, 9, 11, 51070, 51742⟩,
  ⟨20, 9, 11, 1008281, 1012537⟩,
  ⟨14, 9, 11, 1032606, 1034814⟩,
  ⟨31, 9, 11, 1051070, 1051742⟩,
  ⟨30, 9, 5, 18404, 19076⟩,
  ⟨29, 9, 5, 25124, 25796⟩,
  ⟨18, 9, 5, 35332, 37540⟩,
  ⟨17, 9, 5, 40332, 42540⟩,
  ⟨27, 9, 5, 46868, 47540⟩,
  ⟨36, 9, 5, 52380, 53564⟩,
  ⟨45, 9, 5, 58404, 60612⟩,
  ⟨35, 9, 5, 65452, 66636⟩,
  ⟨49, 9, 5, 91508, 95764⟩,
  ⟨25, 9, 5, 96508, 100764⟩,
  ⟨30, 9, 5, 1018404, 1019076⟩,
  ⟨29, 9, 5, 1025124, 1025796⟩,
  ⟨18, 9, 5, 1035332, 1037540⟩,
  ⟨17, 9, 5, 1040332, 1042540⟩,
  ⟨27, 9, 5, 1046868, 1047540⟩,
  ⟨36, 9, 5, 1052380, 1053564⟩,
  ⟨45, 9, 5, 1058404, 1060612⟩,
  ⟨35, 9, 5, 1065452, 1066636⟩,
  ⟨15, 9, 14, 27606, 29814⟩,
  ⟨33, 9, 14, 36070, 36742⟩,
  ⟨44, 9, 14, 44142, 46350⟩,
  ⟨15, 9, 14, 1027606, 1029814⟩,
  ⟨33, 9, 14, 1036070, 1036742⟩,
  ⟨44, 9, 14, 1044142, 1046350⟩,
  ⟨15, 14, 15, 32964, 35172⟩,
  ⟨15, 14, 15, 1032964, 1035172⟩,
  ⟨30, 14, 9, 14582, 15254⟩,
  ⟨29, 14, 9, 21302, 21974⟩,
  ⟨18, 14, 9, 29974, 32182⟩,
  ⟨36, 14, 9, 48046, 49230⟩,
  ⟨45, 14, 9, 53046, 55254⟩,
  ⟨49, 14, 9, 84102, 88358⟩,
  ⟨25, 14, 9, 89102, 93358⟩,
  ⟨30, 14, 9, 1014582, 1015254⟩,
  ⟨29, 14, 9, 1021302, 1021974⟩,
  ⟨18, 14, 9, 1029974, 1032182⟩,
  ⟨36, 14, 9, 1048046, 1049230⟩,
  ⟨45, 14, 9, 1053046, 1055254⟩,
  ⟨33, 14, 19, 39892, 40564⟩,
  ⟨44, 14, 19, 49500, 51708⟩,
  ⟨33, 14, 19, 1039892, 1040564⟩,
  ⟨44, 14, 19, 1049500, 1051708⟩,
  ⟨22, 14, 16, 31158, 32342⟩,
  ⟨22, 14, 16, 1031158, 1032342⟩,
  ⟨12, 19, 21, 4697, 11417⟩,
  ⟨33, 19, 21, 43714, 50434⟩,
  ⟨12, 19, 21, 254697, 261417⟩,
  ⟨12, 19, 21, 504697, 511417⟩,
  ⟨12, 19, 21, 754697, 761417⟩,
  ⟨12, 19, 21, 1004697, 1011417⟩,
  ⟨33, 19, 21, 1043714, 1050434⟩,
  ⟨12, 19, 21, 1254697, 1261417⟩,
  ⟨12, 19, 21, 1504697, 1511417⟩,
  ⟨12, 19, 21, 1754697, 1761417⟩,
  ⟨42, 19, 22, 5881, 17721⟩,
  ⟨42, 19, 22, 1005881, 1017721⟩,
  ⟨13, 19, 20, 10760, 11432⟩,
  ⟨43, 19, 20, 15880, 17064⟩,
  ⟨44, 19, 20, 54858, 57066⟩,
  ⟨13, 19, 20, 260760, 261432⟩,
  ⟨13, 19, 20, 510760, 511432⟩,
  ⟨13, 19, 20, 760760, 761432⟩,
  ⟨13, 19, 20, 1010760, 1011432⟩,
  ⟨43, 19, 20, 1015880, 1017064⟩,
  ⟨44, 19, 20, 1054858, 1057066⟩,
  ⟨13, 19, 20, 1260760, 1261432⟩,
  ⟨13, 19, 20, 1510760, 1511432⟩,
  ⟨13, 19, 20, 1760760, 1761432⟩,
  ⟨30, 19, 14, 10760, 11432⟩,
  ⟨45, 19, 14, 47688, 49896⟩,
  ⟨49, 19, 14, 76696, 80952⟩,
  ⟨30, 19, 14, 1010760, 1011432⟩,
  ⟨45, 19, 14, 1047688, 1049896⟩,
  ⟨8, 24, 25, 19970, 26690⟩,
  ⟨8, 24, 25, 519970, 526690⟩,
  ⟨8, 24, 25, 1019970, 1026690⟩,
  ⟨8, 24, 25, 1519970, 1526690⟩,
  ⟨9, 24, 28, 24970, 31690⟩,
  ⟨9, 24, 28, 524970, 531690⟩,
  ⟨9, 24, 28, 1024970, 1031690⟩,
  ⟨9, 24, 28, 1524970, 1531690⟩,
  ⟨10, 24, 29, 10760, 11432⟩,
  ⟨11, 24, 29, 15760, 16432⟩,
  ⟨23, 24, 29, 20760, 32920⟩,
  ⟨37, 24, 29, 78008, 79192⟩,
  ⟨10, 24, 29, 510760, 511432⟩,
  ⟨11, 24, 29, 515760, 516432⟩,
  ⟨23, 24, 29, 520760, 532920⟩,
  ⟨10, 24, 29, 1010760, 1011432⟩,
  ⟨11, 24, 29, 1015760, 1016432⟩,
  ⟨23, 24, 29, 1020760, 1032920⟩,
  ⟨37, 24, 29, 1078008, 1079192⟩,
  ⟨10, 24, 29, 1510760, 1511432⟩,
  ⟨11, 24, 29, 1515760, 1516432⟩,
  ⟨23, 24, 29, 1520760, 1532920⟩,
  ⟨8, 29, 24, 16148, 16820⟩,
  ⟨9, 29, 24, 21148, 21820⟩,
  ⟨8, 29, 24, 516148, 516820⟩,
  ⟨9, 29, 24, 521148, 521820⟩,
  ⟨8, 29, 24, 1016148, 1016820⟩,
  ⟨9, 29, 24, 1021148, 1021820⟩,
  ⟨8, 29, 24, 1516148, 1516820⟩,
  ⟨9, 29, 24, 1521148, 1521820⟩,
  ⟨10, 29, 33, 14582, 15254⟩,
  ⟨11, 29, 33, 19582, 20254⟩,
  ⟨23, 29, 33, 36070, 48230⟩,
  ⟨24, 29, 33, 48230, 60390⟩,
  ⟨37, 29, 33, 82342, 83526⟩,
  ⟨38, 29, 33, 87342, 88526⟩,
  ⟨26, 29, 33, 100294, 102502⟩,
  ⟨10, 29, 33, 514582, 515254⟩,
  ⟨11, 29, 33, 519582, 520254⟩,
  ⟨23, 29, 33, 536070, 548230⟩,
  ⟨24, 29, 33, 548230, 560390⟩,
  ⟨10, 29, 33, 1014582, 1015254⟩,
  ⟨11, 29, 33, 1019582, 1020254⟩,
  ⟨23, 29, 33, 1036070, 1048230⟩,
  ⟨24, 29, 33, 1048230, 1060390⟩,
  ⟨37, 29, 33, 1082342, 1083526⟩,
  ⟨38, 29, 33, 1087342, 1088526⟩,
  ⟨10, 29, 33, 1514582, 1515254⟩,
  ⟨11, 29, 33, 1519582, 1520254⟩,
  ⟨23, 29, 33, 1536070, 1548230⟩,
  ⟨24, 29, 33, 1548230, 1560390⟩,
  ⟨21, 33, 34, 8281, 12537⟩,
  ⟨16, 33, 34, 35398, 37606⟩,
  ⟨32, 33, 34, 42790, 43462⟩,
  ⟨21, 33, 34, 1008281, 1012537⟩,
  ⟨16, 33, 34, 1035398, 1037606⟩,
  ⟨32, 33, 34, 1042790, 1043462⟩,
  ⟨8, 33, 29, 12326, 12998⟩,
  ⟨9, 33, 29, 17326, 17998⟩,
  ⟨8, 33, 29, 512326, 512998⟩,
  ⟨9, 33, 29, 517326, 517998⟩,
  ⟨8, 33, 29, 1012326, 1012998⟩,
  ⟨9, 33, 29, 1017326, 1017998⟩,
  ⟨8, 33, 29, 1512326, 1512998⟩,
  ⟨9, 33, 29, 1517326, 1517998⟩,
  ⟨10, 33, 38, 18404, 19076⟩,
  ⟨11, 33, 38, 23404, 24076⟩,
  ⟨28, 33, 38, 40148, 40820⟩,
  ⟨19, 33, 38, 45332, 47540⟩,
  ⟨23, 33, 38, 51380, 63540⟩,
  ⟨24, 33, 38, 63540, 75700⟩,
  ⟨37, 33, 38, 86676, 87860⟩,
  ⟨38, 33, 38, 91676, 92860⟩
]
def windows2 : List AutoTSN.Window := [
  ⟨39, 33, 38, 96676, 97860⟩,
  ⟨26, 33, 38, 105652, 107860⟩,
  ⟨10, 33, 38, 518404, 519076⟩,
  ⟨11, 33, 38, 523404, 524076⟩,
  ⟨23, 33, 38, 551380, 563540⟩,
  ⟨24, 33, 38, 563540, 575700⟩,
  ⟨10, 33, 38, 1018404, 1019076⟩,
  ⟨11, 33, 38, 1023404, 1024076⟩,
  ⟨28, 33, 38, 1040148, 1040820⟩,
  ⟨19, 33, 38, 1045332, 1047540⟩,
  ⟨23, 33, 38, 1051380, 1063540⟩,
  ⟨24, 33, 38, 1063540, 1075700⟩,
  ⟨37, 33, 38, 1086676, 1087860⟩,
  ⟨38, 33, 38, 1091676, 1092860⟩,
  ⟨39, 33, 38, 1096676, 1097860⟩,
  ⟨10, 33, 38, 1518404, 1519076⟩,
  ⟨11, 33, 38, 1523404, 1524076⟩,
  ⟨23, 33, 38, 1551380, 1563540⟩,
  ⟨24, 33, 38, 1563540, 1575700⟩,
  ⟨2, 38, 39, 18504, 25224⟩,
  ⟨2, 38, 39, 1018504, 1025224⟩,
  ⟨3, 38, 41, 23504, 30224⟩,
  ⟨3, 38, 41, 1023504, 1030224⟩,
  ⟨10, 38, 0, 22226, 22898⟩,
  ⟨11, 38, 0, 27226, 27898⟩,
  ⟨6, 38, 0, 32226, 32898⟩,
  ⟨7, 38, 0, 37226, 37898⟩,
  ⟨28, 38, 0, 43970, 44642⟩,
  ⟨19, 38, 0, 50690, 52898⟩,
  ⟨23, 38, 0, 66690, 78850⟩,
  ⟨24, 38, 0, 78850, 91010⟩,
  ⟨37, 38, 0, 91010, 92194⟩,
  ⟨38, 38, 0, 96010, 97194⟩,
  ⟨39, 38, 0, 101010, 102194⟩,
  ⟨40, 38, 0, 106010, 107194⟩,
  ⟨26, 38, 0, 111010, 113218⟩,
  ⟨10, 38, 0, 522226, 522898⟩,
  ⟨11, 38, 0, 527226, 527898⟩,
  ⟨23, 38, 0, 566690, 578850⟩,
  ⟨24, 38, 0, 578850, 591010⟩,
  ⟨10, 38, 0, 1022226, 1022898⟩,
  ⟨11, 38, 0, 1027226, 1027898⟩,
  ⟨6, 38, 0, 1032226, 1032898⟩,
  ⟨7, 38, 0, 1037226, 1037898⟩,
  ⟨28, 38, 0, 1043970, 1044642⟩,
  ⟨19, 38, 0, 1050690, 1052898⟩,
  ⟨23, 38, 0, 1066690, 1078850⟩,
  ⟨24, 38, 0, 1078850, 1091010⟩,
  ⟨37, 38, 0, 1091010, 1092194⟩,
  ⟨38, 38, 0, 1096010, 1097194⟩,
  ⟨39, 38, 0, 1101010, 1102194⟩,
  ⟨40, 38, 0, 1106010, 1107194⟩,
  ⟨10, 38, 0, 1522226, 1522898⟩,
  ⟨11, 38, 0, 1527226, 1527898⟩,
  ⟨23, 38, 0, 1566690, 1578850⟩,
  ⟨24, 38, 0, 1578850, 1591010⟩,
  ⟨8, 38, 33, 8504, 9176⟩,
  ⟨9, 38, 33, 13504, 14176⟩,
  ⟨16, 38, 33, 30040, 32248⟩,
  ⟨32, 38, 33, 38968, 39640⟩,
  ⟨8, 38, 33, 508504, 509176⟩,
  ⟨9, 38, 33, 513504, 514176⟩,
  ⟨8, 38, 33, 1008504, 1009176⟩,
  ⟨9, 38, 33, 1013504, 1014176⟩,
  ⟨16, 38, 33, 1030040, 1032248⟩,
  ⟨32, 38, 33, 1038968, 1039640⟩,
  ⟨8, 38, 33, 1508504, 1509176⟩,
  ⟨9, 38, 33, 1513504, 1514176⟩,
  ⟨26, 31, 29, 95061, 97269⟩,
  ⟨25, 16, 14, 81821, 86077⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1 ++ windows2

def ports0 : List AutoTSN.Port := [
  -- CAM-2-p1
  { src := 10, dst := 9, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- CAM-5-p0
  { src := 26, dst := 24, base := 0, entries := [⟨0, 5575, 0⟩, ⟨5575, 17735, 128⟩, ⟨17735, 493239, 127⟩, ⟨493239, 505575, 0⟩, ⟨505575, 517735, 128⟩, ⟨517735, 993239, 127⟩, ⟨993239, 1005575, 0⟩, ⟨1005575, 1017735, 128⟩, ⟨1017735, 1493239, 127⟩, ⟨1493239, 1505575, 0⟩, ⟨1505575, 1517735, 128⟩, ⟨1517735, 1993239, 127⟩, ⟨1993239, 2000000, 0⟩] },
  -- CAM-6-p0
  { src := 30, dst := 29, base := 0, entries := [⟨0, 20709, 127⟩, ⟨20709, 33045, 0⟩, ⟨33045, 45205, 128⟩, ⟨45205, 520709, 127⟩, ⟨520709, 533045, 0⟩, ⟨533045, 545205, 128⟩, ⟨545205, 1020709, 127⟩, ⟨1020709, 1033045, 0⟩, ⟨1033045, 1045205, 128⟩, ⟨1045205, 1520709, 127⟩, ⟨1520709, 1533045, 0⟩, ⟨1533045, 1545205, 128⟩, ⟨1545205, 2000000, 127⟩] },
  -- CAM-7-p0
  { src := 35, dst := 33, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 5256, 128⟩, ⟨5256, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1005256, 128⟩, ⟨1005256, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- DRV-1A-p1
  { src := 6, dst := 5, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- DRV-1B-p1
  { src := 8, dst := 5, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- DRV-4-p0
  { src := 21, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 127640, 127⟩, ⟨127640, 251000, 0⟩, ⟨251000, 257720, 128⟩, ⟨257720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 627640, 127⟩, ⟨627640, 751000, 0⟩, ⟨751000, 757720, 128⟩, ⟨757720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1127640, 127⟩, ⟨1127640, 1251000, 0⟩, ⟨1251000, 1257720, 128⟩, ⟨1257720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1627640, 127⟩, ⟨1627640, 1751000, 0⟩, ⟨1751000, 1757720, 128⟩, ⟨1757720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- DRV-5A-p0
  { src := 25, dst := 24, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 507720, 128⟩, ⟨507720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1507720, 128⟩, ⟨1507720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- DRV-5B-p0
  { src := 28, dst := 24, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 12720, 128⟩, ⟨12720, 382640, 127⟩, ⟨382640, 506000, 0⟩, ⟨506000, 512720, 128⟩, ⟨512720, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1012720, 128⟩, ⟨1012720, 1382640, 127⟩, ⟨1382640, 1506000, 0⟩, ⟨1506000, 1512720, 128⟩, ⟨1512720, 1882640, 127⟩, ⟨1882640, 2000000, 0⟩] },
  -- DRV-8A-p0
  { src := 39, dst := 38, base := 0, entries := [⟨0, 22466, 0⟩, ⟨22466, 29186, 128⟩, ⟨29186, 899106, 127⟩, ⟨899106, 1022466, 0⟩, ⟨1022466, 1029186, 128⟩, ⟨1029186, 1899106, 127⟩, ⟨1899106, 2000000, 0⟩] },
  -- DRV-8B-p0
  { src := 41, dst := 38, base := 0, entries := [⟨0, 27466, 0⟩, ⟨27466, 34186, 128⟩, ⟨34186, 904106, 127⟩, ⟨904106, 1027466, 0⟩, ⟨1027466, 1034186, 128⟩, ⟨1034186, 1904106, 127⟩, ⟨1904106, 2000000, 0⟩] },
  -- HMI-p1
  { src := 3, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2184, 128⟩, ⟨2184, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- IO-1-p1
  { src := 7, dst := 5, base := 0, entries := [⟨0, 59906, 0⟩, ⟨59906, 71746, 128⟩, ⟨71746, 936546, 127⟩, ⟨936546, 1059906, 0⟩, ⟨1059906, 1071746, 128⟩, ⟨1071746, 1936546, 127⟩, ⟨1936546, 2000000, 0⟩] },
  -- IO-2-p0
  { src := 12, dst := 9, base := 0, entries := [⟨0, 50572, 0⟩, ⟨50572, 62412, 128⟩, ⟨62412, 927212, 127⟩, ⟨927212, 1050572, 0⟩, ⟨1050572, 1062412, 128⟩, ⟨1062412, 1927212, 127⟩, ⟨1927212, 2000000, 0⟩] },
  -- IO-3-p0
  { src := 17, dst := 14, base := 0, entries := [⟨0, 33166, 0⟩, ⟨33166, 45006, 128⟩, ⟨45006, 909806, 127⟩, ⟨909806, 1033166, 0⟩, ⟨1033166, 1045006, 128⟩, ⟨1045006, 1909806, 127⟩, ⟨1909806, 2000000, 0⟩] },
  -- IO-4-p1
  { src := 22, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- IO-5-p0
  { src := 27, dst := 24, base := 0, entries := [⟨0, 63128, 0⟩, ⟨63128, 74968, 128⟩, ⟨74968, 939768, 127⟩, ⟨939768, 1063128, 0⟩, ⟨1063128, 1074968, 128⟩, ⟨1074968, 1939768, 127⟩, ⟨1939768, 2000000, 0⟩] },
  -- IO-6-p0
  { src := 32, dst := 29, base := 0, entries := [⟨0, 72462, 0⟩, ⟨72462, 84302, 128⟩, ⟨84302, 949102, 127⟩, ⟨949102, 1072462, 0⟩, ⟨1072462, 1084302, 128⟩, ⟨1084302, 1949102, 127⟩, ⟨1949102, 2000000, 0⟩] },
  -- IO-7-p0
  { src := 36, dst := 33, base := 0, entries := [⟨0, 81796, 0⟩, ⟨81796, 93636, 128⟩, ⟨93636, 958436, 127⟩, ⟨958436, 1081796, 0⟩, ⟨1081796, 1093636, 128⟩, ⟨1093636, 1958436, 127⟩, ⟨1958436, 2000000, 0⟩] },
  -- IO-8-p0
  { src := 40, dst := 38, base := 0, entries := [⟨0, 91130, 0⟩, ⟨91130, 102970, 128⟩, ⟨102970, 967770, 127⟩, ⟨967770, 1091130, 0⟩, ⟨1091130, 1102970, 128⟩, ⟨1102970, 1967770, 127⟩, ⟨1967770, 2000000, 0⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- LC-2-p1
  { src := 13, dst := 9, base := 0, entries := [⟨0, 37108, 0⟩, ⟨37108, 43828, 128⟩, ⟨43828, 913748, 127⟩, ⟨913748, 1037108, 0⟩, ⟨1037108, 1043828, 128⟩, ⟨1043828, 1913748, 127⟩, ⟨1913748, 2000000, 0⟩] },
  -- LC-7-p0
  { src := 37, dst := 33, base := 0, entries := [⟨0, 30388, 0⟩, ⟨30388, 37108, 128⟩, ⟨37108, 907028, 127⟩, ⟨907028, 1030388, 0⟩, ⟨1030388, 1037108, 128⟩, ⟨1037108, 1907028, 127⟩, ⟨1907028, 2000000, 0⟩] },
  -- PLC-1-p2
  { src := 1, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2344, 128⟩, ⟨2344, 6000, 0⟩, ⟨6000, 7344, 128⟩, ⟨7344, 11000, 0⟩, ⟨11000, 13880, 128⟩, ⟨13880, 16000, 0⟩, ⟨16000, 18880, 128⟩, ⟨18880, 19464, 0⟩, ⟨19464, 25928, 128⟩, ⟨25928, 28208, 0⟩, ⟨28208, 30416, 128⟩, ⟨30416, 34232, 0⟩, ⟨34232, 43576, 128⟩, ⟨43576, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 501672, 128⟩, ⟨501672, 506000, 0⟩, ⟨506000, 506672, 128⟩, ⟨506672, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002344, 128⟩, ⟨1002344, 1006000, 0⟩, ⟨1006000, 1007344, 128⟩, ⟨1007344, 1011000, 0⟩, ⟨1011000, 1013880, 128⟩, ⟨1013880, 1016000, 0⟩, ⟨1016000, 1018880, 128⟩, ⟨1018880, 1019464, 0⟩, ⟨1019464, 1021672, 128⟩, ⟨1021672, 1028208, 0⟩, ⟨1028208, 1030416, 128⟩, ⟨1030416, 1034232, 0⟩, ⟨1034232, 1035416, 128⟩, ⟨1035416, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1501672, 128⟩, ⟨1501672, 1506000, 0⟩, ⟨1506000, 1506672, 128⟩, ⟨1506672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- PLC-4-p1
  { src := 20, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2856, 128⟩, ⟨2856, 30119, 127⟩, ⟨30119, 42455, 0⟩, ⟨42455, 44663, 128⟩, ⟨44663, 57079, 127⟩, ⟨57079, 69415, 0⟩, ⟨69415, 73671, 128⟩, ⟨73671, 238664, 127⟩, ⟨238664, 251000, 0⟩, ⟨251000, 251672, 128⟩, ⟨251672, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 501672, 128⟩, ⟨501672, 738664, 127⟩, ⟨738664, 751000, 0⟩, ⟨751000, 751672, 128⟩, ⟨751672, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1002856, 128⟩, ⟨1002856, 1030119, 127⟩, ⟨1030119, 1042455, 0⟩, ⟨1042455, 1044663, 128⟩, ⟨1044663, 1238664, 127⟩, ⟨1238664, 1251000, 0⟩, ⟨1251000, 1251672, 128⟩, ⟨1251672, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1501672, 128⟩, ⟨1501672, 1738664, 127⟩, ⟨1738664, 1751000, 0⟩, ⟨1751000, 1751672, 128⟩, ⟨1751672, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- RC-2-p1
  { src := 11, dst := 9, base := 0, entries := [⟨0, 22763, 127⟩, ⟨22763, 35099, 0⟩, ⟨35099, 37307, 128⟩, ⟨37307, 1022763, 127⟩, ⟨1022763, 1035099, 0⟩, ⟨1035099, 1037307, 128⟩, ⟨1037307, 2000000, 127⟩] },
  -- RC-3-p1
  { src := 15, dst := 14, base := 0, entries := [⟨0, 12405, 127⟩, ⟨12405, 24741, 0⟩, ⟨24741, 28133, 128⟩, ⟨28133, 1012405, 127⟩, ⟨1012405, 1024741, 0⟩, ⟨1024741, 1028133, 128⟩, ⟨1028133, 2000000, 127⟩] },
  -- RC-7-p0
  { src := 34, dst := 33, base := 0, entries := [⟨0, 27763, 127⟩, ⟨27763, 40099, 0⟩, ⟨40099, 42307, 128⟩, ⟨42307, 1027763, 127⟩, ⟨1027763, 1040099, 0⟩, ⟨1040099, 1042307, 128⟩, ⟨1042307, 2000000, 127⟩] },
  -- SIO-3-p1
  { src := 18, dst := 14, base := 0, entries := [⟨0, 11542, 0⟩, ⟨11542, 18262, 128⟩, ⟨18262, 888182, 127⟩, ⟨888182, 1011542, 0⟩, ⟨1011542, 1018262, 128⟩, ⟨1018262, 1888182, 127⟩, ⟨1888182, 2000000, 0⟩] },
  -- SIO-4-p1
  { src := 23, dst := 19, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7720, 128⟩, ⟨7720, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1007720, 128⟩, ⟨1007720, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- SPLC-p0
  { src := 2, dst := 0, base := 0, entries := [⟨0, 18696, 0⟩, ⟨18696, 32136, 128⟩, ⟨32136, 33696, 0⟩, ⟨33696, 40416, 128⟩, ⟨40416, 895336, 127⟩, ⟨895336, 1018696, 0⟩, ⟨1018696, 1032136, 128⟩, ⟨1032136, 1033696, 0⟩, ⟨1033696, 1040416, 128⟩, ⟨1040416, 1895336, 127⟩, ⟨1895336, 2000000, 0⟩] },
  -- SW-0-p6
  { src := 0, dst := 4, base := 0, entries := [⟨0, 16602, 127⟩, ⟨16602, 28938, 0⟩, ⟨28938, 33194, 128⟩, ⟨33194, 69664, 127⟩, ⟨69664, 82000, 0⟩, ⟨82000, 110576, 128⟩, ⟨110576, 111320, 0⟩, ⟨111320, 115576, 128⟩, ⟨115576, 569664, 127⟩, ⟨569664, 582000, 0⟩, ⟨582000, 606320, 128⟩, ⟨606320, 1069664, 127⟩, ⟨1069664, 1082000, 0⟩, ⟨1082000, 1106320, 128⟩, ⟨1106320, 1569664, 127⟩, ⟨1569664, 1582000, 0⟩, ⟨1582000, 1606320, 128⟩, ⟨1606320, 2000000, 127⟩] },
  -- SW-0-p0
  { src := 0, dst := 3, base := 0, entries := [⟨0, 34250, 127⟩, ⟨34250, 46586, 0⟩, ⟨46586, 54746, 128⟩, ⟨54746, 2000000, 127⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- SW-0-p3
  { src := 0, dst := 1, base := 0, entries := [⟨0, 5234, 0⟩, ⟨5234, 6418, 128⟩, ⟨6418, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 26048, 0⟩, ⟨26048, 26720, 128⟩, ⟨26720, 31048, 0⟩, ⟨31048, 31720, 128⟩, ⟨31720, 36048, 0⟩, ⟨36048, 36720, 128⟩, ⟨36720, 41048, 0⟩, ⟨41048, 41720, 128⟩, ⟨41720, 46048, 0⟩, ⟨46048, 48256, 128⟩, ⟨48256, 51048, 0⟩, ⟨51048, 53256, 128⟩, ⟨53256, 56048, 0⟩, ⟨56048, 58256, 128⟩, ⟨58256, 61048, 0⟩, ⟨61048, 62232, 128⟩, ⟨62232, 69120, 0⟩, ⟨69120, 71328, 128⟩, ⟨71328, 74120, 0⟩, ⟨74120, 75304, 128⟩, ⟨75304, 79120, 0⟩, ⟨79120, 80304, 128⟩, ⟨80304, 83008, 127⟩, ⟨83008, 95344, 0⟩, ⟨95344, 96528, 128⟩, ⟨96528, 100344, 0⟩, ⟨100344, 101528, 128⟩, ⟨101528, 105344, 0⟩, ⟨105344, 106528, 128⟩, ⟨106528, 110344, 0⟩, ⟨110344, 111528, 128⟩, ⟨111528, 116368, 0⟩, ⟨116368, 118576, 128⟩, ⟨118576, 513712, 127⟩, ⟨513712, 526048, 0⟩, ⟨526048, 526720, 128⟩, ⟨526720, 531048, 0⟩, ⟨531048, 531720, 128⟩, ⟨531720, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1026048, 0⟩, ⟨1026048, 1026720, 128⟩, ⟨1026720, 1031048, 0⟩, ⟨1031048, 1031720, 128⟩, ⟨1031720, 1036048, 0⟩, ⟨1036048, 1036720, 128⟩, ⟨1036720, 1041048, 0⟩, ⟨1041048, 1041720, 128⟩, ⟨1041720, 1046048, 0⟩, ⟨1046048, 1048256, 128⟩, ⟨1048256, 1051048, 0⟩, ⟨1051048, 1053256, 128⟩, ⟨1053256, 1056048, 0⟩, ⟨1056048, 1058256, 128⟩, ⟨1058256, 1061048, 0⟩, ⟨1061048, 1062232, 128⟩, ⟨1062232, 1069120, 0⟩, ⟨1069120, 1071328, 128⟩, ⟨1071328, 1074120, 0⟩, ⟨1074120, 1075304, 128⟩, ⟨1075304, 1079120, 0⟩, ⟨1079120, 1080304, 128⟩, ⟨1080304, 1083008, 127⟩, ⟨1083008, 1095344, 0⟩, ⟨1095344, 1096528, 128⟩, ⟨1096528, 1100344, 0⟩, ⟨1100344, 1101528, 128⟩, ⟨1101528, 1105344, 0⟩, ⟨1105344, 1106528, 128⟩, ⟨1106528, 1110344, 0⟩, ⟨1110344, 1111528, 128⟩, ⟨1111528, 1513712, 127⟩, ⟨1513712, 1526048, 0⟩, ⟨1526048, 1526720, 128⟩, ⟨1526720, 1531048, 0⟩, ⟨1531048, 1531720, 128⟩, ⟨1531720, 1992898, 127⟩, ⟨1992898, 2000000, 0⟩] },
  -- SW-0-p7
  { src := 0, dst := 2, base := 0, entries := [⟨0, 26048, 0⟩, ⟨26048, 39488, 128⟩, ⟨39488, 47792, 0⟩, ⟨47792, 61232, 128⟩, ⟨61232, 902688, 127⟩, ⟨902688, 1026048, 0⟩, ⟨1026048, 1039488, 128⟩, ⟨1039488, 1047792, 0⟩, ⟨1047792, 1061232, 128⟩, ⟨1061232, 1902688, 127⟩, ⟨1902688, 2000000, 0⟩] },
  -- SW-0-p1
  { src := 0, dst := 5, base := 0, entries := [⟨0, 5354, 0⟩, ⟨5354, 6026, 128⟩, ⟨6026, 10354, 0⟩, ⟨10354, 11026, 128⟩, ⟨11026, 16890, 0⟩, ⟨16890, 19098, 128⟩, ⟨19098, 21890, 0⟩, ⟨21890, 24098, 128⟩, ⟨24098, 28426, 0⟩, ⟨28426, 29098, 128⟩, ⟨29098, 33426, 0⟩, ⟨33426, 35634, 128⟩, ⟨35634, 38426, 0⟩, ⟨38426, 39610, 128⟩, ⟨39610, 43426, 0⟩, ⟨43426, 44098, 128⟩, ⟨44098, 993018, 127⟩, ⟨993018, 1005354, 0⟩, ⟨1005354, 1006026, 128⟩, ⟨1006026, 1010354, 0⟩, ⟨1010354, 1011026, 128⟩, ⟨1011026, 1016890, 0⟩, ⟨1016890, 1019098, 128⟩, ⟨1019098, 1021890, 0⟩, ⟨1021890, 1024098, 128⟩, ⟨1024098, 1028426, 0⟩, ⟨1028426, 1029098, 128⟩, ⟨1029098, 1033426, 0⟩, ⟨1033426, 1035634, 128⟩, ⟨1035634, 1038426, 0⟩, ⟨1038426, 1039610, 128⟩, ⟨1039610, 1043426, 0⟩, ⟨1043426, 1044098, 128⟩, ⟨1044098, 1993018, 127⟩, ⟨1993018, 2000000, 0⟩] },
  -- SW-0-p5
  { src := 0, dst := 38, base := 0, entries := [⟨0, 4682, 0⟩, ⟨4682, 5354, 128⟩, ⟨5354, 9682, 0⟩, ⟨9682, 10354, 128⟩, ⟨10354, 14682, 0⟩, ⟨14682, 15354, 128⟩, ⟨15354, 19682, 0⟩, ⟨19682, 20354, 128⟩, ⟨20354, 24682, 0⟩, ⟨24682, 26890, 128⟩, ⟨26890, 35146, 0⟩, ⟨35146, 35818, 128⟩, ⟨35818, 492346, 127⟩, ⟨492346, 504682, 0⟩, ⟨504682, 505354, 128⟩, ⟨505354, 509682, 0⟩, ⟨509682, 510354, 128⟩, ⟨510354, 992346, 127⟩, ⟨992346, 1004682, 0⟩, ⟨1004682, 1005354, 128⟩, ⟨1005354, 1009682, 0⟩, ⟨1009682, 1010354, 128⟩, ⟨1010354, 1014682, 0⟩, ⟨1014682, 1015354, 128⟩, ⟨1015354, 1019682, 0⟩, ⟨1019682, 1020354, 128⟩, ⟨1020354, 1024682, 0⟩, ⟨1024682, 1026890, 128⟩, ⟨1026890, 1035146, 0⟩, ⟨1035146, 1035818, 128⟩, ⟨1035818, 1492346, 127⟩, ⟨1492346, 1504682, 0⟩, ⟨1504682, 1505354, 128⟩, ⟨1505354, 1509682, 0⟩, ⟨1509682, 1510354, 128⟩, ⟨1510354, 1992346, 127⟩, ⟨1992346, 2000000, 0⟩] },
  -- SW-1-p3
  { src := 5, dst := 6, base := 0, entries := [⟨0, 9176, 0⟩, ⟨9176, 15896, 128⟩, ⟨15896, 885816, 127⟩, ⟨885816, 1009176, 0⟩, ⟨1009176, 1015896, 128⟩, ⟨1015896, 1885816, 127⟩, ⟨1885816, 2000000, 0⟩] },
  -- SW-1-p1
  { src := 5, dst := 8, base := 0, entries := [⟨0, 14176, 0⟩, ⟨14176, 20896, 128⟩, ⟨20896, 890816, 127⟩, ⟨890816, 1014176, 0⟩, ⟨1014176, 1020896, 128⟩, ⟨1020896, 1890816, 127⟩, ⟨1890816, 2000000, 0⟩] },
  -- SW-1-p0
  { src := 5, dst := 7, base := 0, entries := [⟨0, 42760, 0⟩, ⟨42760, 54600, 128⟩, ⟨54600, 919400, 127⟩, ⟨919400, 1042760, 0⟩, ⟨1042760, 1054600, 128⟩, ⟨1054600, 1919400, 127⟩, ⟨1919400, 2000000, 0⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- SW-1-p7
  { src := 5, dst := 0, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 28946, 0⟩, ⟨28946, 29618, 128⟩, ⟨29618, 40690, 0⟩, ⟨40690, 42898, 128⟩, ⟨42898, 45690, 0⟩, ⟨45690, 47898, 128⟩, ⟨47898, 50690, 0⟩, ⟨50690, 51362, 128⟩, ⟨51362, 56714, 0⟩, ⟨56714, 57898, 128⟩, ⟨57898, 63762, 0⟩, ⟨63762, 65970, 128⟩, ⟨65970, 69786, 0⟩, ⟨69786, 70970, 128⟩, ⟨70970, 74786, 0⟩, ⟨74786, 75970, 128⟩, ⟨75970, 86578, 127⟩, ⟨86578, 98914, 0⟩, ⟨98914, 103170, 128⟩, ⟨103170, 103914, 0⟩, ⟨103914, 108170, 128⟩, ⟨108170, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1028946, 0⟩, ⟨1028946, 1029618, 128⟩, ⟨1029618, 1040690, 0⟩, ⟨1040690, 1042898, 128⟩, ⟨1042898, 1045690, 0⟩, ⟨1045690, 1047898, 128⟩, ⟨1047898, 1050690, 0⟩, ⟨1050690, 1051362, 128⟩, ⟨1051362, 1056714, 0⟩, ⟨1056714, 1057898, 128⟩, ⟨1057898, 1063762, 0⟩, ⟨1063762, 1065970, 128⟩, ⟨1065970, 1069786, 0⟩, ⟨1069786, 1070970, 128⟩, ⟨1070970, 1074786, 0⟩, ⟨1074786, 1075970, 128⟩, ⟨1075970, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- SW-1-p5
  { src := 5, dst := 9, base := 0, entries := [⟨0, 9912, 127⟩, ⟨9912, 22248, 0⟩, ⟨22248, 24456, 128⟩, ⟨24456, 27248, 0⟩, ⟨27248, 29456, 128⟩, ⟨29456, 32248, 0⟩, ⟨32248, 32920, 128⟩, ⟨32920, 38784, 0⟩, ⟨38784, 40992, 128⟩, ⟨40992, 47248, 0⟩, ⟨47248, 47920, 128⟩, ⟨47920, 1009912, 127⟩, ⟨1009912, 1022248, 0⟩, ⟨1022248, 1024456, 128⟩, ⟨1024456, 1027248, 0⟩, ⟨1027248, 1029456, 128⟩, ⟨1029456, 1032248, 0⟩, ⟨1032248, 1032920, 128⟩, ⟨1032920, 1038784, 0⟩, ⟨1038784, 1040992, 128⟩, ⟨1040992, 1047248, 0⟩, ⟨1047248, 1047920, 128⟩, ⟨1047920, 2000000, 127⟩] },
  -- SW-2-p0
  { src := 9, dst := 11, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 20270, 127⟩, ⟨20270, 32606, 0⟩, ⟨32606, 34814, 128⟩, ⟨34814, 38734, 127⟩, ⟨38734, 51070, 0⟩, ⟨51070, 51742, 128⟩, ⟨51742, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1020270, 127⟩, ⟨1020270, 1032606, 0⟩, ⟨1032606, 1034814, 128⟩, ⟨1034814, 1038734, 127⟩, ⟨1038734, 1051070, 0⟩, ⟨1051070, 1051742, 128⟩, ⟨1051742, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- SW-2-p7
  { src := 9, dst := 5, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 25124, 0⟩, ⟨25124, 25796, 128⟩, ⟨25796, 35332, 0⟩, ⟨35332, 37540, 128⟩, ⟨37540, 40332, 0⟩, ⟨40332, 42540, 128⟩, ⟨42540, 46868, 0⟩, ⟨46868, 47540, 128⟩, ⟨47540, 52380, 0⟩, ⟨52380, 53564, 128⟩, ⟨53564, 58404, 0⟩, ⟨58404, 60612, 128⟩, ⟨60612, 65452, 0⟩, ⟨65452, 66636, 128⟩, ⟨66636, 79172, 127⟩, ⟨79172, 91508, 0⟩, ⟨91508, 95764, 128⟩, ⟨95764, 96508, 0⟩, ⟨96508, 100764, 128⟩, ⟨100764, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1025124, 0⟩, ⟨1025124, 1025796, 128⟩, ⟨1025796, 1035332, 0⟩, ⟨1035332, 1037540, 128⟩, ⟨1037540, 1040332, 0⟩, ⟨1040332, 1042540, 128⟩, ⟨1042540, 1046868, 0⟩, ⟨1046868, 1047540, 128⟩, ⟨1047540, 1052380, 0⟩, ⟨1052380, 1053564, 128⟩, ⟨1053564, 1058404, 0⟩, ⟨1058404, 1060612, 128⟩, ⟨1060612, 1065452, 0⟩, ⟨1065452, 1066636, 128⟩, ⟨1066636, 2000000, 127⟩] },
  -- SW-2-p5
  { src := 9, dst := 14, base := 0, entries := [⟨0, 15270, 127⟩, ⟨15270, 27606, 0⟩, ⟨27606, 29814, 128⟩, ⟨29814, 36070, 0⟩, ⟨36070, 36742, 128⟩, ⟨36742, 44142, 0⟩, ⟨44142, 46350, 128⟩, ⟨46350, 1015270, 127⟩, ⟨1015270, 1027606, 0⟩, ⟨1027606, 1029814, 128⟩, ⟨1029814, 1036070, 0⟩, ⟨1036070, 1036742, 128⟩, ⟨1036742, 1044142, 0⟩, ⟨1044142, 1046350, 128⟩, ⟨1046350, 2000000, 127⟩] },
  -- SW-3-p3
  { src := 14, dst := 15, base := 0, entries := [⟨0, 20628, 127⟩, ⟨20628, 32964, 0⟩, ⟨32964, 35172, 128⟩, ⟨35172, 1020628, 127⟩, ⟨1020628, 1032964, 0⟩, ⟨1032964, 1035172, 128⟩, ⟨1035172, 2000000, 127⟩] },
  -- SW-3-p7
  { src := 14, dst := 9, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 21302, 0⟩, ⟨21302, 21974, 128⟩, ⟨21974, 29974, 0⟩, ⟨29974, 32182, 128⟩, ⟨32182, 35710, 127⟩, ⟨35710, 48046, 0⟩, ⟨48046, 49230, 128⟩, ⟨49230, 53046, 0⟩, ⟨53046, 55254, 128⟩, ⟨55254, 71766, 127⟩, ⟨71766, 84102, 0⟩, ⟨84102, 88358, 128⟩, ⟨88358, 89102, 0⟩, ⟨89102, 93358, 128⟩, ⟨93358, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1021302, 0⟩, ⟨1021302, 1021974, 128⟩, ⟨1021974, 1029974, 0⟩, ⟨1029974, 1032182, 128⟩, ⟨1032182, 1035710, 127⟩, ⟨1035710, 1048046, 0⟩, ⟨1048046, 1049230, 128⟩, ⟨1049230, 1053046, 0⟩, ⟨1053046, 1055254, 128⟩, ⟨1055254, 2000000, 127⟩] }
]
def ports4 : List AutoTSN.Port := [
  -- SW-3-p5
  { src := 14, dst := 19, base := 0, entries := [⟨0, 27556, 127⟩, ⟨27556, 39892, 0⟩, ⟨39892, 40564, 128⟩, ⟨40564, 49500, 0⟩, ⟨49500, 51708, 128⟩, ⟨51708, 1027556, 127⟩, ⟨1027556, 1039892, 0⟩, ⟨1039892, 1040564, 128⟩, ⟨1040564, 1049500, 0⟩, ⟨1049500, 1051708, 128⟩, ⟨1051708, 2000000, 127⟩] },
  -- SW-3-p0
  { src := 14, dst := 16, base := 0, entries := [⟨0, 18822, 127⟩, ⟨18822, 31158, 0⟩, ⟨31158, 32342, 128⟩, ⟨32342, 1018822, 127⟩, ⟨1018822, 1031158, 0⟩, ⟨1031158, 1032342, 128⟩, ⟨1032342, 2000000, 127⟩] },
  -- SW-4-p4
  { src := 19, dst := 21, base := 0, entries := [⟨0, 4697, 0⟩, ⟨4697, 11417, 128⟩, ⟨11417, 43714, 0⟩, ⟨43714, 50434, 128⟩, ⟨50434, 131337, 127⟩, ⟨131337, 254697, 0⟩, ⟨254697, 261417, 128⟩, ⟨261417, 381337, 127⟩, ⟨381337, 504697, 0⟩, ⟨504697, 511417, 128⟩, ⟨511417, 631337, 127⟩, ⟨631337, 754697, 0⟩, ⟨754697, 761417, 128⟩, ⟨761417, 881337, 127⟩, ⟨881337, 1004697, 0⟩, ⟨1004697, 1011417, 128⟩, ⟨1011417, 1043714, 0⟩, ⟨1043714, 1050434, 128⟩, ⟨1050434, 1131337, 127⟩, ⟨1131337, 1254697, 0⟩, ⟨1254697, 1261417, 128⟩, ⟨1261417, 1381337, 127⟩, ⟨1381337, 1504697, 0⟩, ⟨1504697, 1511417, 128⟩, ⟨1511417, 1631337, 127⟩, ⟨1631337, 1754697, 0⟩, ⟨1754697, 1761417, 128⟩, ⟨1761417, 1881337, 127⟩, ⟨1881337, 2000000, 0⟩] },
  -- SW-4-p5
  { src := 19, dst := 22, base := 0, entries := [⟨0, 5881, 0⟩, ⟨5881, 17721, 128⟩, ⟨17721, 882521, 127⟩, ⟨882521, 1005881, 0⟩, ⟨1005881, 1017721, 128⟩, ⟨1017721, 1882521, 127⟩, ⟨1882521, 2000000, 0⟩] },
  -- SW-4-p0
  { src := 19, dst := 20, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 42522, 127⟩, ⟨42522, 54858, 0⟩, ⟨54858, 57066, 128⟩, ⟨57066, 248424, 127⟩, ⟨248424, 260760, 0⟩, ⟨260760, 261432, 128⟩, ⟨261432, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 748424, 127⟩, ⟨748424, 760760, 0⟩, ⟨760760, 761432, 128⟩, ⟨761432, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015880, 0⟩, ⟨1015880, 1017064, 128⟩, ⟨1017064, 1042522, 127⟩, ⟨1042522, 1054858, 0⟩, ⟨1054858, 1057066, 128⟩, ⟨1057066, 1248424, 127⟩, ⟨1248424, 1260760, 0⟩, ⟨1260760, 1261432, 128⟩, ⟨1261432, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1748424, 127⟩, ⟨1748424, 1760760, 0⟩, ⟨1760760, 1761432, 128⟩, ⟨1761432, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- SW-4-p7
  { src := 19, dst := 14, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 35352, 127⟩, ⟨35352, 47688, 0⟩, ⟨47688, 49896, 128⟩, ⟨49896, 64360, 127⟩, ⟨64360, 76696, 0⟩, ⟨76696, 80952, 128⟩, ⟨80952, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1035352, 127⟩, ⟨1035352, 1047688, 0⟩, ⟨1047688, 1049896, 128⟩, ⟨1049896, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- SW-5-p3
  { src := 24, dst := 25, base := 0, entries := [⟨0, 19970, 0⟩, ⟨19970, 26690, 128⟩, ⟨26690, 396610, 127⟩, ⟨396610, 519970, 0⟩, ⟨519970, 526690, 128⟩, ⟨526690, 896610, 127⟩, ⟨896610, 1019970, 0⟩, ⟨1019970, 1026690, 128⟩, ⟨1026690, 1396610, 127⟩, ⟨1396610, 1519970, 0⟩, ⟨1519970, 1526690, 128⟩, ⟨1526690, 1896610, 127⟩, ⟨1896610, 2000000, 0⟩] },
  -- SW-5-p1
  { src := 24, dst := 28, base := 0, entries := [⟨0, 24970, 0⟩, ⟨24970, 31690, 128⟩, ⟨31690, 401610, 127⟩, ⟨401610, 524970, 0⟩, ⟨524970, 531690, 128⟩, ⟨531690, 901610, 127⟩, ⟨901610, 1024970, 0⟩, ⟨1024970, 1031690, 128⟩, ⟨1031690, 1401610, 127⟩, ⟨1401610, 1524970, 0⟩, ⟨1524970, 1531690, 128⟩, ⟨1531690, 1901610, 127⟩, ⟨1901610, 2000000, 0⟩] },
  -- SW-5-p0
  { src := 24, dst := 29, base := 0, entries := [⟨0, 10760, 0⟩, ⟨10760, 11432, 128⟩, ⟨11432, 15760, 0⟩, ⟨15760, 16432, 128⟩, ⟨16432, 20760, 0⟩, ⟨20760, 32920, 128⟩, ⟨32920, 65672, 127⟩, ⟨65672, 78008, 0⟩, ⟨78008, 79192, 128⟩, ⟨79192, 498424, 127⟩, ⟨498424, 510760, 0⟩, ⟨510760, 511432, 128⟩, ⟨511432, 515760, 0⟩, ⟨515760, 516432, 128⟩, ⟨516432, 520760, 0⟩, ⟨520760, 532920, 128⟩, ⟨532920, 998424, 127⟩, ⟨998424, 1010760, 0⟩, ⟨1010760, 1011432, 128⟩, ⟨1011432, 1015760, 0⟩, ⟨1015760, 1016432, 128⟩, ⟨1016432, 1020760, 0⟩, ⟨1020760, 1032920, 128⟩, ⟨1032920, 1065672, 127⟩, ⟨1065672, 1078008, 0⟩, ⟨1078008, 1079192, 128⟩, ⟨1079192, 1498424, 127⟩, ⟨1498424, 1510760, 0⟩, ⟨1510760, 1511432, 128⟩, ⟨1511432, 1515760, 0⟩, ⟨1515760, 1516432, 128⟩, ⟨1516432, 1520760, 0⟩, ⟨1520760, 1532920, 128⟩, ⟨1532920, 1998424, 127⟩, ⟨1998424, 2000000, 0⟩] },
  -- SW-6-p4
  { src := 29, dst := 24, base := 0, entries := [⟨0, 3812, 127⟩, ⟨3812, 16148, 0⟩, ⟨16148, 16820, 128⟩, ⟨16820, 21148, 0⟩, ⟨21148, 21820, 128⟩, ⟨21820, 503812, 127⟩, ⟨503812, 516148, 0⟩, ⟨516148, 516820, 128⟩, ⟨516820, 521148, 0⟩, ⟨521148, 521820, 128⟩, ⟨521820, 1003812, 127⟩, ⟨1003812, 1016148, 0⟩, ⟨1016148, 1016820, 128⟩, ⟨1016820, 1021148, 0⟩, ⟨1021148, 1021820, 128⟩, ⟨1021820, 1503812, 127⟩, ⟨1503812, 1516148, 0⟩, ⟨1516148, 1516820, 128⟩, ⟨1516820, 1521148, 0⟩, ⟨1521148, 1521820, 128⟩, ⟨1521820, 2000000, 127⟩] }
]
def ports5 : List AutoTSN.Port := [
  -- SW-6-p0
  { src := 29, dst := 33, base := 0, entries := [⟨0, 2246, 127⟩, ⟨2246, 14582, 0⟩, ⟨14582, 15254, 128⟩, ⟨15254, 19582, 0⟩, ⟨19582, 20254, 128⟩, ⟨20254, 23734, 127⟩, ⟨23734, 36070, 0⟩, ⟨36070, 60390, 128⟩, ⟨60390, 70006, 127⟩, ⟨70006, 82342, 0⟩, ⟨82342, 83526, 128⟩, ⟨83526, 87342, 0⟩, ⟨87342, 88526, 128⟩, ⟨88526, 100294, 0⟩, ⟨100294, 102502, 128⟩, ⟨102502, 502246, 127⟩, ⟨502246, 514582, 0⟩, ⟨514582, 515254, 128⟩, ⟨515254, 519582, 0⟩, ⟨519582, 520254, 128⟩, ⟨520254, 523734, 127⟩, ⟨523734, 536070, 0⟩, ⟨536070, 560390, 128⟩, ⟨560390, 1002246, 127⟩, ⟨1002246, 1014582, 0⟩, ⟨1014582, 1015254, 128⟩, ⟨1015254, 1019582, 0⟩, ⟨1019582, 1020254, 128⟩, ⟨1020254, 1023734, 127⟩, ⟨1023734, 1036070, 0⟩, ⟨1036070, 1060390, 128⟩, ⟨1060390, 1070006, 127⟩, ⟨1070006, 1082342, 0⟩, ⟨1082342, 1083526, 128⟩, ⟨1083526, 1087342, 0⟩, ⟨1087342, 1088526, 128⟩, ⟨1088526, 1502246, 127⟩, ⟨1502246, 1514582, 0⟩, ⟨1514582, 1515254, 128⟩, ⟨1515254, 1519582, 0⟩, ⟨1519582, 1520254, 128⟩, ⟨1520254, 1523734, 127⟩, ⟨1523734, 1536070, 0⟩, ⟨1536070, 1560390, 128⟩, ⟨1560390, 2000000, 127⟩] },
  -- SW-7-p3
  { src := 33, dst := 34, base := 0, entries := [⟨0, 8281, 0⟩, ⟨8281, 12537, 128⟩, ⟨12537, 23062, 127⟩, ⟨23062, 35398, 0⟩, ⟨35398, 37606, 128⟩, ⟨37606, 42790, 0⟩, ⟨42790, 43462, 128⟩, ⟨43462, 995945, 127⟩, ⟨995945, 1008281, 0⟩, ⟨1008281, 1012537, 128⟩, ⟨1012537, 1023062, 127⟩, ⟨1023062, 1035398, 0⟩, ⟨1035398, 1037606, 128⟩, ⟨1037606, 1042790, 0⟩, ⟨1042790, 1043462, 128⟩, ⟨1043462, 1995945, 127⟩, ⟨1995945, 2000000, 0⟩] },
  -- SW-7-p4
  { src := 33, dst := 29, base := 0, entries := [⟨0, 12326, 0⟩, ⟨12326, 12998, 128⟩, ⟨12998, 17326, 0⟩, ⟨17326, 17998, 128⟩, ⟨17998, 499990, 127⟩, ⟨499990, 512326, 0⟩, ⟨512326, 512998, 128⟩, ⟨512998, 517326, 0⟩, ⟨517326, 517998, 128⟩, ⟨517998, 999990, 127⟩, ⟨999990, 1012326, 0⟩, ⟨1012326, 1012998, 128⟩, ⟨1012998, 1017326, 0⟩, ⟨1017326, 1017998, 128⟩, ⟨1017998, 1499990, 127⟩, ⟨1499990, 1512326, 0⟩, ⟨1512326, 1512998, 128⟩, ⟨1512998, 1517326, 0⟩, ⟨1517326, 1517998, 128⟩, ⟨1517998, 1999990, 127⟩, ⟨1999990, 2000000, 0⟩] },
  -- SW-7-p0
  { src := 33, dst := 38, base := 0, entries := [⟨0, 6068, 127⟩, ⟨6068, 18404, 0⟩, ⟨18404, 19076, 128⟩, ⟨19076, 23404, 0⟩, ⟨23404, 24076, 128⟩, ⟨24076, 27812, 127⟩, ⟨27812, 40148, 0⟩, ⟨40148, 40820, 128⟩, ⟨40820, 45332, 0⟩, ⟨45332, 47540, 128⟩, ⟨47540, 51380, 0⟩, ⟨51380, 75700, 128⟩, ⟨75700, 86676, 0⟩, ⟨86676, 87860, 128⟩, ⟨87860, 91676, 0⟩, ⟨91676, 92860, 128⟩, ⟨92860, 96676, 0⟩, ⟨96676, 97860, 128⟩, ⟨97860, 105652, 0⟩, ⟨105652, 107860, 128⟩, ⟨107860, 506068, 127⟩, ⟨506068, 518404, 0⟩, ⟨518404, 519076, 128⟩, ⟨519076, 523404, 0⟩, ⟨523404, 524076, 128⟩, ⟨524076, 539044, 127⟩, ⟨539044, 551380, 0⟩, ⟨551380, 575700, 128⟩, ⟨575700, 1006068, 127⟩, ⟨1006068, 1018404, 0⟩, ⟨1018404, 1019076, 128⟩, ⟨1019076, 1023404, 0⟩, ⟨1023404, 1024076, 128⟩, ⟨1024076, 1027812, 127⟩, ⟨1027812, 1040148, 0⟩, ⟨1040148, 1040820, 128⟩, ⟨1040820, 1045332, 0⟩, ⟨1045332, 1047540, 128⟩, ⟨1047540, 1051380, 0⟩, ⟨1051380, 1075700, 128⟩, ⟨1075700, 1086676, 0⟩, ⟨1086676, 1087860, 128⟩, ⟨1087860, 1091676, 0⟩, ⟨1091676, 1092860, 128⟩, ⟨1092860, 1096676, 0⟩, ⟨1096676, 1097860, 128⟩, ⟨1097860, 1506068, 127⟩, ⟨1506068, 1518404, 0⟩, ⟨1518404, 1519076, 128⟩, ⟨1519076, 1523404, 0⟩, ⟨1523404, 1524076, 128⟩, ⟨1524076, 1539044, 127⟩, ⟨1539044, 1551380, 0⟩, ⟨1551380, 1575700, 128⟩, ⟨1575700, 2000000, 127⟩] },
  -- SW-8-p3
  { src := 38, dst := 39, base := 0, entries := [⟨0, 18504, 0⟩, ⟨18504, 25224, 128⟩, ⟨25224, 895144, 127⟩, ⟨895144, 1018504, 0⟩, ⟨1018504, 1025224, 128⟩, ⟨1025224, 1895144, 127⟩, ⟨1895144, 2000000, 0⟩] },
  -- SW-8-p1
  { src := 38, dst := 41, base := 0, entries := [⟨0, 23504, 0⟩, ⟨23504, 30224, 128⟩, ⟨30224, 900144, 127⟩, ⟨900144, 1023504, 0⟩, ⟨1023504, 1030224, 128⟩, ⟨1030224, 1900144, 127⟩, ⟨1900144, 2000000, 0⟩] }
]
def ports6 : List AutoTSN.Port := [
  -- SW-8-p0
  { src := 38, dst := 0, base := 0, entries := [⟨0, 9890, 127⟩, ⟨9890, 22226, 0⟩, ⟨22226, 22898, 128⟩, ⟨22898, 27226, 0⟩, ⟨27226, 27898, 128⟩, ⟨27898, 32226, 0⟩, ⟨32226, 32898, 128⟩, ⟨32898, 37226, 0⟩, ⟨37226, 37898, 128⟩, ⟨37898, 43970, 0⟩, ⟨43970, 44642, 128⟩, ⟨44642, 50690, 0⟩, ⟨50690, 52898, 128⟩, ⟨52898, 54354, 127⟩, ⟨54354, 66690, 0⟩, ⟨66690, 92194, 128⟩, ⟨92194, 96010, 0⟩, ⟨96010, 97194, 128⟩, ⟨97194, 101010, 0⟩, ⟨101010, 102194, 128⟩, ⟨102194, 106010, 0⟩, ⟨106010, 107194, 128⟩, ⟨107194, 111010, 0⟩, ⟨111010, 113218, 128⟩, ⟨113218, 509890, 127⟩, ⟨509890, 522226, 0⟩, ⟨522226, 522898, 128⟩, ⟨522898, 527226, 0⟩, ⟨527226, 527898, 128⟩, ⟨527898, 554354, 127⟩, ⟨554354, 566690, 0⟩, ⟨566690, 591010, 128⟩, ⟨591010, 1009890, 127⟩, ⟨1009890, 1022226, 0⟩, ⟨1022226, 1022898, 128⟩, ⟨1022898, 1027226, 0⟩, ⟨1027226, 1027898, 128⟩, ⟨1027898, 1032226, 0⟩, ⟨1032226, 1032898, 128⟩, ⟨1032898, 1037226, 0⟩, ⟨1037226, 1037898, 128⟩, ⟨1037898, 1043970, 0⟩, ⟨1043970, 1044642, 128⟩, ⟨1044642, 1050690, 0⟩, ⟨1050690, 1052898, 128⟩, ⟨1052898, 1054354, 127⟩, ⟨1054354, 1066690, 0⟩, ⟨1066690, 1092194, 128⟩, ⟨1092194, 1096010, 0⟩, ⟨1096010, 1097194, 128⟩, ⟨1097194, 1101010, 0⟩, ⟨1101010, 1102194, 128⟩, ⟨1102194, 1106010, 0⟩, ⟨1106010, 1107194, 128⟩, ⟨1107194, 1509890, 127⟩, ⟨1509890, 1522226, 0⟩, ⟨1522226, 1522898, 128⟩, ⟨1522898, 1527226, 0⟩, ⟨1527226, 1527898, 128⟩, ⟨1527898, 1554354, 127⟩, ⟨1554354, 1566690, 0⟩, ⟨1566690, 1591010, 128⟩, ⟨1591010, 2000000, 127⟩] },
  -- SW-8-p4
  { src := 38, dst := 33, base := 0, entries := [⟨0, 8504, 0⟩, ⟨8504, 9176, 128⟩, ⟨9176, 13504, 0⟩, ⟨13504, 14176, 128⟩, ⟨14176, 17704, 127⟩, ⟨17704, 30040, 0⟩, ⟨30040, 32248, 128⟩, ⟨32248, 38968, 0⟩, ⟨38968, 39640, 128⟩, ⟨39640, 496168, 127⟩, ⟨496168, 508504, 0⟩, ⟨508504, 509176, 128⟩, ⟨509176, 513504, 0⟩, ⟨513504, 514176, 128⟩, ⟨514176, 996168, 127⟩, ⟨996168, 1008504, 0⟩, ⟨1008504, 1009176, 128⟩, ⟨1009176, 1013504, 0⟩, ⟨1013504, 1014176, 128⟩, ⟨1014176, 1017704, 127⟩, ⟨1017704, 1030040, 0⟩, ⟨1030040, 1032248, 128⟩, ⟨1032248, 1038968, 0⟩, ⟨1038968, 1039640, 128⟩, ⟨1039640, 1496168, 127⟩, ⟨1496168, 1508504, 0⟩, ⟨1508504, 1509176, 128⟩, ⟨1509176, 1513504, 0⟩, ⟨1513504, 1514176, 128⟩, ⟨1514176, 1996168, 127⟩, ⟨1996168, 2000000, 0⟩] },
  -- TST-6-p0
  { src := 31, dst := 29, base := 0, entries := [⟨0, 82725, 127⟩, ⟨82725, 95061, 0⟩, ⟨95061, 97269, 128⟩, ⟨97269, 2000000, 127⟩] },
  -- WC-3-p1
  { src := 16, dst := 14, base := 0, entries := [⟨0, 69485, 127⟩, ⟨69485, 81821, 0⟩, ⟨81821, 86077, 128⟩, ⟨86077, 2000000, 127⟩] }
]
def ports : List AutoTSN.Port := ports0 ++ ports1 ++ ports2 ++ ports3 ++ ports4 ++ ports5 ++ ports6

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
