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
Network: Three-car train
SHA-256 of the certificate inputs: 0e33f3f62a43f77f26cf3bc2190965e0ba0699febf82df683e300e90a5a5577f
Devices: 31, cables: 31, streams: 48, windows: 449. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- SW-1A
  ⟨1000, 1000⟩, -- SW-1B
  ⟨1000, 1000⟩, -- TCMS-1
  ⟨1000, 1000⟩, -- ETCS-1
  ⟨1000, 1000⟩, -- DMI-1
  ⟨1000, 1000⟩, -- DCU-1L
  ⟨1000, 1000⟩, -- CAM-1
  ⟨1000, 1000⟩, -- TRU-1
  ⟨1000, 1000⟩, -- BCU-1
  ⟨1000, 1000⟩, -- HVAC-1
  ⟨1000, 1000⟩, -- DCU-1R
  ⟨1000, 1000⟩, -- SW-2A
  ⟨1000, 1000⟩, -- SW-2B
  ⟨1000, 1000⟩, -- SRV-2
  ⟨1000, 1000⟩, -- RAD-2
  ⟨1000, 1000⟩, -- PIS-2
  ⟨1000, 1000⟩, -- DCU-2L
  ⟨1000, 1000⟩, -- HVAC-2
  ⟨1000, 1000⟩, -- BCU-2
  ⟨1000, 1000⟩, -- DCU-2R
  ⟨1000, 1000⟩, -- SW-3A
  ⟨1000, 1000⟩, -- SW-3B
  ⟨1000, 1000⟩, -- DCU-3L
  ⟨1000, 1000⟩, -- DMI-3
  ⟨1000, 1000⟩, -- PIS-3
  ⟨1000, 1000⟩, -- TCMS-3
  ⟨1000, 1000⟩, -- DCU-3R
  ⟨1000, 1000⟩, -- HVAC-3
  ⟨1000, 1000⟩, -- BCU-3
  ⟨1000, 1000⟩, -- TRU-3
  ⟨1000, 1000⟩ -- CAM-3
]

def links : List AutoTSN.Link := [
  ⟨2, 0, 1000, 40⟩,
  ⟨3, 0, 100, 40⟩,
  ⟨4, 0, 100, 40⟩,
  ⟨5, 0, 100, 40⟩,
  ⟨6, 1, 1000, 40⟩,
  ⟨7, 1, 100, 40⟩,
  ⟨8, 1, 100, 40⟩,
  ⟨9, 1, 100, 40⟩,
  ⟨10, 1, 100, 40⟩,
  ⟨13, 11, 1000, 40⟩,
  ⟨14, 11, 1000, 40⟩,
  ⟨15, 11, 100, 40⟩,
  ⟨16, 11, 100, 40⟩,
  ⟨17, 12, 100, 40⟩,
  ⟨18, 12, 100, 40⟩,
  ⟨19, 12, 100, 40⟩,
  ⟨22, 20, 100, 40⟩,
  ⟨23, 20, 100, 40⟩,
  ⟨24, 20, 100, 40⟩,
  ⟨25, 20, 1000, 40⟩,
  ⟨26, 21, 100, 40⟩,
  ⟨27, 21, 100, 40⟩,
  ⟨28, 21, 100, 40⟩,
  ⟨29, 21, 100, 40⟩,
  ⟨30, 21, 1000, 40⟩,
  ⟨0, 11, 1000, 140⟩,
  ⟨11, 20, 1000, 140⟩,
  ⟨1, 12, 1000, 140⟩,
  ⟨12, 21, 1000, 140⟩,
  ⟨0, 1, 1000, 30⟩,
  ⟨20, 21, 1000, 30⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [2, 0, 1, 8] },
  -- S2
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [8, 1, 0, 2] },
  -- S3
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [2, 0, 1, 12, 18] },
  -- S4
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [18, 12, 1, 0, 2] },
  -- S5
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [2, 0, 11, 20, 21, 28] },
  -- S6
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [28, 21, 12, 1, 0, 2] },
  -- S7
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [2, 0, 1, 7] },
  -- S8
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [7, 1, 0, 2] },
  -- S9
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [2, 0, 11, 20, 21, 29] },
  -- S10
  { size := 256, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [29, 21, 12, 1, 0, 2] },
  -- S11
  { size := 256, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [3, 0, 2] },
  -- S12
  { size := 256, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [2, 0, 3] },
  -- S13
  { size := 1000, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [3, 0, 4] },
  -- S14
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [4, 0, 3] },
  -- S15
  { size := 128, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [3, 0, 1, 8] },
  -- S16
  { size := 128, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [3, 0, 1, 12, 18] },
  -- S17
  { size := 128, period := 1000000, latency := 400000, jitter := 20000, within := true, route := [3, 0, 11, 20, 21, 28] },
  -- S18
  { size := 1500, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [2, 0, 11, 20, 25] },
  -- S19
  { size := 512, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [25, 20, 11, 0, 2] },
  -- S20
  { size := 1000, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 4] },
  -- S21
  { size := 1000, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [25, 20, 23] },
  -- S22
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [4, 0, 2] },
  -- S23
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 5] },
  -- S24
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [5, 0, 2] },
  -- S25
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 1, 10] },
  -- S26
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [10, 1, 0, 2] },
  -- S27
  { size := 128, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [2, 0, 1, 9] },
  -- S28
  { size := 256, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [9, 1, 0, 2] },
  -- S29
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 11, 16] },
  -- S30
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [16, 11, 0, 2] },
  -- S31
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 1, 12, 19] },
  -- S32
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [19, 12, 1, 0, 2] },
  -- S33
  { size := 128, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [2, 0, 1, 12, 17] },
  -- S34
  { size := 256, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [17, 12, 1, 0, 2] },
  -- S35
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 11, 20, 22] },
  -- S36
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [22, 20, 11, 0, 2] },
  -- S37
  { size := 128, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 11, 20, 21, 26] },
  -- S38
  { size := 128, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [26, 21, 12, 1, 0, 2] },
  -- S39
  { size := 128, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [2, 0, 11, 20, 21, 27] },
  -- S40
  { size := 256, period := 4000000, latency := 4000000, jitter := 400000, within := true, route := [27, 21, 12, 1, 0, 2] },
  -- S41
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [13, 11, 15] },
  -- S42
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [13, 11, 20, 24] },
  -- S43
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [6, 1, 0, 11, 13] },
  -- S44
  { size := 1500, period := 500000, latency := 500000, jitter := 50000, within := true, route := [30, 21, 20, 11, 13] },
  -- S45
  { size := 1500, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [6, 1, 0, 4] },
  -- S46
  { size := 512, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [14, 11, 0, 2] },
  -- S47
  { size := 1000, period := 4000000, latency := 2000000, jitter := 200000, within := true, route := [2, 0, 11, 14] },
  -- S48
  { size := 1500, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [14, 11, 13] }
]

def windows0 : List AutoTSN.Window := [
  ⟨1, 8, 1, 1000, 23080⟩,
  ⟨1, 8, 1, 1001000, 1023080⟩,
  ⟨1, 8, 1, 2001000, 2023080⟩,
  ⟨1, 8, 1, 3001000, 3023080⟩,
  ⟨3, 18, 12, 1000, 23080⟩,
  ⟨3, 18, 12, 1001000, 1023080⟩,
  ⟨3, 18, 12, 2001000, 2023080⟩,
  ⟨3, 18, 12, 3001000, 3023080⟩,
  ⟨5, 28, 21, 1000, 23080⟩,
  ⟨5, 28, 21, 1001000, 1023080⟩,
  ⟨5, 28, 21, 2001000, 2023080⟩,
  ⟨5, 28, 21, 3001000, 3023080⟩,
  ⟨42, 6, 1, 36616, 48776⟩,
  ⟨42, 6, 1, 536616, 548776⟩,
  ⟨44, 6, 1, 548776, 560936⟩,
  ⟨42, 6, 1, 1036616, 1048776⟩,
  ⟨42, 6, 1, 1536616, 1548776⟩,
  ⟨42, 6, 1, 2036616, 2048776⟩,
  ⟨42, 6, 1, 2536616, 2548776⟩,
  ⟨44, 6, 1, 2548776, 2560936⟩,
  ⟨42, 6, 1, 3036616, 3048776⟩,
  ⟨42, 6, 1, 3536616, 3548776⟩,
  ⟨43, 30, 21, 48776, 60936⟩,
  ⟨43, 30, 21, 548776, 560936⟩,
  ⟨43, 30, 21, 1048776, 1060936⟩,
  ⟨43, 30, 21, 1548776, 1560936⟩,
  ⟨43, 30, 21, 2048776, 2060936⟩,
  ⟨43, 30, 21, 2548776, 2560936⟩,
  ⟨43, 30, 21, 3048776, 3060936⟩,
  ⟨43, 30, 21, 3548776, 3560936⟩,
  ⟨23, 5, 0, 78310, 90150⟩,
  ⟨23, 5, 0, 2078310, 2090150⟩,
  ⟨25, 10, 1, 64096, 75936⟩,
  ⟨25, 10, 1, 2064096, 2075936⟩,
  ⟨29, 16, 11, 1676, 13516⟩,
  ⟨29, 16, 11, 2001676, 2013516⟩,
  ⟨31, 19, 12, 54772, 66612⟩,
  ⟨31, 19, 12, 2054772, 2066612⟩,
  ⟨35, 22, 20, 49662, 61502⟩,
  ⟨35, 22, 20, 2049662, 2061502⟩,
  ⟨37, 26, 21, 40448, 52288⟩,
  ⟨37, 26, 21, 2040448, 2052288⟩,
  ⟨21, 4, 0, 1000, 12840⟩,
  ⟨13, 4, 0, 13448, 25288⟩,
  ⟨21, 4, 0, 2001000, 2012840⟩,
  ⟨13, 4, 0, 2013448, 2025288⟩,
  ⟨10, 3, 0, 1000, 23080⟩,
  ⟨16, 3, 0, 23080, 34920⟩,
  ⟨15, 3, 0, 34920, 46760⟩,
  ⟨14, 3, 0, 46760, 58600⟩,
  ⟨12, 3, 0, 58600, 140200⟩,
  ⟨10, 3, 0, 1001000, 1023080⟩,
  ⟨16, 3, 0, 1023080, 1034920⟩,
  ⟨15, 3, 0, 1034920, 1046760⟩,
  ⟨14, 3, 0, 1046760, 1058600⟩,
  ⟨10, 3, 0, 2001000, 2023080⟩,
  ⟨16, 3, 0, 2023080, 2034920⟩,
  ⟨15, 3, 0, 2034920, 2046760⟩,
  ⟨14, 3, 0, 2046760, 2058600⟩,
  ⟨12, 3, 0, 2058600, 2140200⟩,
  ⟨10, 3, 0, 3001000, 3023080⟩,
  ⟨16, 3, 0, 3023080, 3034920⟩,
  ⟨15, 3, 0, 3034920, 3046760⟩,
  ⟨14, 3, 0, 3046760, 3058600⟩,
  ⟨27, 9, 1, 3038856, 3060936⟩,
  ⟨33, 17, 12, 67484, 89564⟩,
  ⟨39, 27, 21, 1028160, 1050240⟩,
  ⟨47, 14, 11, 54946, 67106⟩,
  ⟨45, 14, 11, 73498, 77754⟩,
  ⟨47, 14, 11, 2054946, 2067106⟩,
  ⟨41, 13, 11, 8604, 20764⟩,
  ⟨40, 13, 11, 20764, 32924⟩,
  ⟨41, 13, 11, 2008604, 2020764⟩,
  ⟨40, 13, 11, 2020764, 2032924⟩,
  ⟨22, 0, 5, 16848, 28688⟩,
  ⟨19, 0, 4, 28824, 110424⟩,
  ⟨12, 0, 4, 143240, 224840⟩,
  ⟨44, 0, 4, 579166, 700766⟩,
  ⟨12, 0, 4, 2143240, 2224840⟩,
  ⟨44, 0, 4, 2579166, 2700766⟩,
  ⟨11, 0, 3, 6248, 28328⟩,
  ⟨13, 0, 3, 28328, 40168⟩,
  ⟨11, 0, 3, 1006248, 1028328⟩,
  ⟨11, 0, 3, 2006248, 2028328⟩,
  ⟨13, 0, 3, 2028328, 2040168⟩,
  ⟨11, 0, 3, 3006248, 3028328⟩,
  ⟨2, 0, 1, 10664, 12872⟩,
  ⟨0, 0, 1, 15664, 17872⟩,
  ⟨6, 0, 1, 20664, 22872⟩,
  ⟨26, 0, 1, 30800, 31984⟩,
  ⟨24, 0, 1, 44144, 45328⟩,
  ⟨15, 0, 1, 49800, 50984⟩,
  ⟨32, 0, 1, 56304, 57488⟩,
  ⟨14, 0, 1, 61640, 62824⟩,
  ⟨30, 0, 1, 1004040, 1005224⟩,
  ⟨2, 0, 1, 1010664, 1012872⟩,
  ⟨0, 0, 1, 1015664, 1017872⟩,
  ⟨6, 0, 1, 1020664, 1022872⟩,
  ⟨15, 0, 1, 1049800, 1050984⟩,
  ⟨14, 0, 1, 1061640, 1062824⟩,
  ⟨2, 0, 1, 2010664, 2012872⟩,
  ⟨0, 0, 1, 2015664, 2017872⟩,
  ⟨6, 0, 1, 2020664, 2022872⟩,
  ⟨15, 0, 1, 2049800, 2050984⟩,
  ⟨14, 0, 1, 2061640, 2062824⟩,
  ⟨2, 0, 1, 3010664, 3012872⟩,
  ⟨0, 0, 1, 3015664, 3017872⟩,
  ⟨6, 0, 1, 3020664, 3022872⟩,
  ⟨15, 0, 1, 3049800, 3050984⟩,
  ⟨14, 0, 1, 3061640, 3062824⟩,
  ⟨4, 0, 11, 8456, 10664⟩,
  ⟨8, 0, 11, 13456, 15664⟩,
  ⟨16, 0, 11, 37960, 39144⟩,
  ⟨17, 0, 11, 42960, 55120⟩,
  ⟨46, 0, 11, 55120, 63280⟩,
  ⟨42, 0, 11, 67006, 79166⟩,
  ⟨42, 0, 11, 567006, 579166⟩,
  ⟨4, 0, 11, 1008456, 1010664⟩,
  ⟨8, 0, 11, 1013456, 1015664⟩,
  ⟨34, 0, 11, 1021848, 1023032⟩,
  ⟨28, 0, 11, 1030800, 1031984⟩,
  ⟨16, 0, 11, 1037960, 1039144⟩,
  ⟨17, 0, 11, 1042960, 1055120⟩,
  ⟨42, 0, 11, 1067006, 1079166⟩,
  ⟨42, 0, 11, 1567006, 1579166⟩,
  ⟨4, 0, 11, 2008456, 2010664⟩,
  ⟨8, 0, 11, 2013456, 2015664⟩,
  ⟨16, 0, 11, 2037960, 2039144⟩,
  ⟨17, 0, 11, 2042960, 2055120⟩,
  ⟨42, 0, 11, 2067006, 2079166⟩,
  ⟨42, 0, 11, 2567006, 2579166⟩,
  ⟨4, 0, 11, 3008456, 3010664⟩,
  ⟨8, 0, 11, 3013456, 3015664⟩,
  ⟨38, 0, 11, 3021848, 3023032⟩,
  ⟨36, 0, 11, 3030800, 3031984⟩,
  ⟨16, 0, 11, 3037960, 3039144⟩,
  ⟨17, 0, 11, 3042960, 3055120⟩,
  ⟨42, 0, 11, 3067006, 3079166⟩,
  ⟨42, 0, 11, 3567006, 3579166⟩,
  ⟨21, 0, 2, 15880, 17064⟩,
  ⟨29, 0, 2, 20880, 22064⟩,
  ⟨10, 0, 2, 26120, 28328⟩,
  ⟨1, 0, 2, 31358, 33566⟩,
  ⟨3, 0, 2, 36706, 38914⟩,
  ⟨5, 0, 2, 42054, 44262⟩,
  ⟨9, 0, 2, 47054, 49262⟩,
  ⟨7, 0, 2, 52054, 54262⟩,
  ⟨18, 0, 2, 58342, 62598⟩,
  ⟨37, 0, 2, 68190, 69374⟩,
  ⟨35, 0, 2, 73190, 74374⟩,
  ⟨31, 0, 2, 78190, 79374⟩,
  ⟨25, 0, 2, 83190, 84374⟩,
  ⟨45, 0, 2, 88190, 92446⟩,
  ⟨23, 0, 2, 93190, 94374⟩,
  ⟨33, 0, 2, 103190, 105398⟩,
  ⟨10, 0, 2, 1026120, 1028328⟩,
  ⟨1, 0, 2, 1031358, 1033566⟩,
  ⟨3, 0, 2, 1036706, 1038914⟩,
  ⟨5, 0, 2, 1042054, 1044262⟩,
  ⟨9, 0, 2, 1047054, 1049262⟩,
  ⟨7, 0, 2, 1052054, 1054262⟩,
  ⟨18, 0, 2, 1058342, 1062598⟩,
  ⟨39, 0, 2, 1069214, 1071422⟩,
  ⟨21, 0, 2, 2015880, 2017064⟩,
  ⟨29, 0, 2, 2020880, 2022064⟩,
  ⟨10, 0, 2, 2026120, 2028328⟩,
  ⟨1, 0, 2, 2031358, 2033566⟩,
  ⟨3, 0, 2, 2036706, 2038914⟩,
  ⟨5, 0, 2, 2042054, 2044262⟩,
  ⟨9, 0, 2, 2047054, 2049262⟩,
  ⟨7, 0, 2, 2052054, 2054262⟩,
  ⟨18, 0, 2, 2058342, 2062598⟩,
  ⟨37, 0, 2, 2068190, 2069374⟩,
  ⟨35, 0, 2, 2073190, 2074374⟩,
  ⟨31, 0, 2, 2078190, 2079374⟩,
  ⟨25, 0, 2, 2083190, 2084374⟩,
  ⟨23, 0, 2, 2093190, 2094374⟩,
  ⟨10, 0, 2, 3026120, 3028328⟩,
  ⟨1, 0, 2, 3031358, 3033566⟩,
  ⟨3, 0, 2, 3036706, 3038914⟩,
  ⟨5, 0, 2, 3042054, 3044262⟩,
  ⟨9, 0, 2, 3047054, 3049262⟩,
  ⟨7, 0, 2, 3052054, 3054262⟩,
  ⟨18, 0, 2, 3058342, 3062598⟩,
  ⟨27, 0, 2, 3069214, 3071422⟩,
  ⟨0, 1, 8, 20902, 42982⟩,
  ⟨14, 1, 8, 65854, 77694⟩,
  ⟨0, 1, 8, 1020902, 1042982⟩,
  ⟨14, 1, 8, 1065854, 1077694⟩,
  ⟨0, 1, 8, 2020902, 2042982⟩,
  ⟨14, 1, 8, 2065854, 2077694⟩,
  ⟨0, 1, 8, 3020902, 3042982⟩,
  ⟨14, 1, 8, 3065854, 3077694⟩,
  ⟨24, 1, 10, 48358, 60198⟩,
  ⟨26, 1, 9, 35014, 46854⟩,
  ⟨1, 1, 0, 26120, 28328⟩,
  ⟨3, 1, 0, 31468, 33676⟩,
  ⟨5, 1, 0, 36816, 39024⟩,
  ⟨9, 1, 0, 41816, 44024⟩,
  ⟨7, 1, 0, 46816, 49024⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨42, 1, 0, 51816, 63976⟩,
  ⟨37, 1, 0, 63976, 65160⟩,
  ⟨31, 1, 0, 73976, 75160⟩,
  ⟨25, 1, 0, 78976, 80160⟩,
  ⟨33, 1, 0, 97952, 100160⟩,
  ⟨42, 1, 0, 551816, 563976⟩,
  ⟨44, 1, 0, 563976, 576136⟩,
  ⟨1, 1, 0, 1026120, 1028328⟩,
  ⟨3, 1, 0, 1031468, 1033676⟩,
  ⟨5, 1, 0, 1036816, 1039024⟩,
  ⟨9, 1, 0, 1041816, 1044024⟩,
  ⟨7, 1, 0, 1046816, 1049024⟩,
  ⟨42, 1, 0, 1051816, 1063976⟩,
  ⟨39, 1, 0, 1063976, 1066184⟩,
  ⟨42, 1, 0, 1551816, 1563976⟩,
  ⟨1, 1, 0, 2026120, 2028328⟩,
  ⟨3, 1, 0, 2031468, 2033676⟩,
  ⟨5, 1, 0, 2036816, 2039024⟩,
  ⟨9, 1, 0, 2041816, 2044024⟩,
  ⟨7, 1, 0, 2046816, 2049024⟩,
  ⟨42, 1, 0, 2051816, 2063976⟩,
  ⟨37, 1, 0, 2063976, 2065160⟩,
  ⟨31, 1, 0, 2073976, 2075160⟩,
  ⟨25, 1, 0, 2078976, 2080160⟩,
  ⟨42, 1, 0, 2551816, 2563976⟩,
  ⟨44, 1, 0, 2563976, 2576136⟩,
  ⟨1, 1, 0, 3026120, 3028328⟩,
  ⟨3, 1, 0, 3031468, 3033676⟩,
  ⟨5, 1, 0, 3036816, 3039024⟩,
  ⟨9, 1, 0, 3041816, 3044024⟩,
  ⟨7, 1, 0, 3046816, 3049024⟩,
  ⟨42, 1, 0, 3051816, 3063976⟩,
  ⟨27, 1, 0, 3063976, 3066184⟩,
  ⟨42, 1, 0, 3551816, 3563976⟩,
  ⟨2, 1, 12, 15902, 18110⟩,
  ⟨15, 1, 12, 54014, 55198⟩,
  ⟨32, 1, 12, 60518, 61702⟩,
  ⟨30, 1, 12, 1008254, 1009438⟩,
  ⟨2, 1, 12, 1015902, 1018110⟩,
  ⟨15, 1, 12, 1054014, 1055198⟩,
  ⟨2, 1, 12, 2015902, 2018110⟩,
  ⟨15, 1, 12, 2054014, 2055198⟩,
  ⟨2, 1, 12, 3015902, 3018110⟩,
  ⟨15, 1, 12, 3054014, 3055198⟩,
  ⟨6, 1, 7, 25902, 47982⟩,
  ⟨6, 1, 7, 1025902, 1047982⟩,
  ⟨6, 1, 7, 2025902, 2047982⟩,
  ⟨6, 1, 7, 3025902, 3047982⟩,
  ⟨28, 11, 16, 1035124, 1046964⟩,
  ⟨40, 11, 15, 35964, 157564⟩,
  ⟨40, 11, 15, 2035964, 2157564⟩,
  ⟨46, 11, 14, 66420, 74580⟩,
  ⟨47, 11, 13, 70146, 82306⟩,
  ⟨42, 11, 13, 82306, 94466⟩,
  ⟨43, 11, 13, 94466, 106626⟩,
  ⟨42, 11, 13, 582306, 594466⟩,
  ⟨43, 11, 13, 594466, 606626⟩,
  ⟨42, 11, 13, 1082306, 1094466⟩,
  ⟨43, 11, 13, 1094466, 1106626⟩,
  ⟨42, 11, 13, 1582306, 1594466⟩,
  ⟨43, 11, 13, 1594466, 1606626⟩,
  ⟨47, 11, 13, 2070146, 2082306⟩,
  ⟨42, 11, 13, 2082306, 2094466⟩,
  ⟨43, 11, 13, 2094466, 2106626⟩,
  ⟨42, 11, 13, 2582306, 2594466⟩,
  ⟨43, 11, 13, 2594466, 2606626⟩,
  ⟨42, 11, 13, 3082306, 3094466⟩,
  ⟨43, 11, 13, 3094466, 3106626⟩,
  ⟨42, 11, 13, 3582306, 3594466⟩,
  ⟨43, 11, 13, 3594466, 3606626⟩,
  ⟨29, 11, 0, 16556, 17740⟩,
  ⟨18, 11, 0, 50946, 55202⟩,
  ⟨35, 11, 0, 68866, 70050⟩,
  ⟨45, 11, 0, 80794, 85050⟩,
  ⟨18, 11, 0, 1050946, 1055202⟩,
  ⟨29, 11, 0, 2016556, 2017740⟩,
  ⟨18, 11, 0, 2050946, 2055202⟩,
  ⟨35, 11, 0, 2068866, 2070050⟩,
  ⟨18, 11, 0, 3050946, 3055202⟩,
  ⟨4, 11, 20, 13804, 16012⟩,
  ⟨8, 11, 20, 18804, 21012⟩,
  ⟨41, 11, 20, 23804, 35964⟩,
  ⟨16, 11, 20, 42284, 43468⟩,
  ⟨17, 11, 20, 58260, 70420⟩,
  ⟨4, 11, 20, 1013804, 1016012⟩,
  ⟨8, 11, 20, 1018804, 1021012⟩,
  ⟨34, 11, 20, 1026172, 1027356⟩,
  ⟨16, 11, 20, 1042284, 1043468⟩,
  ⟨17, 11, 20, 1058260, 1070420⟩,
  ⟨4, 11, 20, 2013804, 2016012⟩,
  ⟨8, 11, 20, 2018804, 2021012⟩,
  ⟨41, 11, 20, 2023804, 2035964⟩,
  ⟨16, 11, 20, 2042284, 2043468⟩,
  ⟨17, 11, 20, 2058260, 2070420⟩,
  ⟨4, 11, 20, 3013804, 3016012⟩,
  ⟨8, 11, 20, 3018804, 3021012⟩,
  ⟨38, 11, 20, 3026172, 3027356⟩,
  ⟨36, 11, 20, 3035124, 3036308⟩,
  ⟨16, 11, 20, 3042284, 3043468⟩,
  ⟨17, 11, 20, 3058260, 3070420⟩,
  ⟨2, 12, 18, 21250, 43330⟩,
  ⟨15, 12, 18, 58338, 70178⟩,
  ⟨2, 12, 18, 1021250, 1043330⟩,
  ⟨15, 12, 18, 1058338, 1070178⟩,
  ⟨2, 12, 18, 2021250, 2043330⟩,
  ⟨15, 12, 18, 2058338, 2070178⟩,
  ⟨2, 12, 18, 3021250, 3043330⟩,
  ⟨15, 12, 18, 3058338, 3070178⟩,
  ⟨30, 12, 19, 1012578, 1024418⟩,
  ⟨32, 12, 17, 64842, 76682⟩,
  ⟨3, 12, 1, 26120, 28328⟩,
  ⟨5, 12, 1, 31468, 33676⟩,
  ⟨9, 12, 1, 36468, 38676⟩,
  ⟨37, 12, 1, 59652, 60836⟩,
  ⟨31, 12, 1, 69652, 70836⟩,
  ⟨33, 12, 1, 92604, 94812⟩,
  ⟨3, 12, 1, 1026120, 1028328⟩,
  ⟨5, 12, 1, 1031468, 1033676⟩,
  ⟨9, 12, 1, 1036468, 1038676⟩,
  ⟨39, 12, 1, 1058628, 1060836⟩,
  ⟨3, 12, 1, 2026120, 2028328⟩,
  ⟨5, 12, 1, 2031468, 2033676⟩,
  ⟨9, 12, 1, 2036468, 2038676⟩,
  ⟨37, 12, 1, 2059652, 2060836⟩,
  ⟨31, 12, 1, 2069652, 2070836⟩,
  ⟨3, 12, 1, 3026120, 3028328⟩,
  ⟨5, 12, 1, 3031468, 3033676⟩,
  ⟨9, 12, 1, 3036468, 3038676⟩,
  ⟨34, 20, 22, 1030496, 1042336⟩,
  ⟨20, 20, 23, 51710, 133310⟩,
  ⟨41, 20, 24, 39104, 160704⟩,
  ⟨41, 20, 24, 2039104, 2160704⟩,
  ⟨18, 20, 11, 43550, 47806⟩,
  ⟨35, 20, 11, 64542, 65726⟩,
  ⟨43, 20, 11, 79166, 91326⟩,
  ⟨43, 20, 11, 579166, 591326⟩,
  ⟨18, 20, 11, 1043550, 1047806⟩,
  ⟨43, 20, 11, 1079166, 1091326⟩,
  ⟨43, 20, 11, 1579166, 1591326⟩,
  ⟨18, 20, 11, 2043550, 2047806⟩,
  ⟨35, 20, 11, 2064542, 2065726⟩,
  ⟨43, 20, 11, 2079166, 2091326⟩,
  ⟨43, 20, 11, 2579166, 2591326⟩,
  ⟨18, 20, 11, 3043550, 3047806⟩,
  ⟨43, 20, 11, 3079166, 3091326⟩,
  ⟨43, 20, 11, 3579166, 3591326⟩,
  ⟨4, 20, 21, 19152, 21360⟩,
  ⟨8, 20, 21, 24152, 26360⟩,
  ⟨16, 20, 21, 46608, 47792⟩,
  ⟨4, 20, 21, 1019152, 1021360⟩,
  ⟨8, 20, 21, 1024152, 1026360⟩,
  ⟨16, 20, 21, 1046608, 1047792⟩,
  ⟨4, 20, 21, 2019152, 2021360⟩,
  ⟨8, 20, 21, 2024152, 2026360⟩,
  ⟨16, 20, 21, 2046608, 2047792⟩,
  ⟨4, 20, 21, 3019152, 3021360⟩,
  ⟨8, 20, 21, 3024152, 3026360⟩,
  ⟨38, 20, 21, 3030496, 3031680⟩,
  ⟨36, 20, 21, 3039448, 3040632⟩,
  ⟨16, 20, 21, 3046608, 3047792⟩,
  ⟨17, 20, 25, 73560, 85720⟩,
  ⟨17, 20, 25, 1073560, 1085720⟩,
  ⟨17, 20, 25, 2073560, 2085720⟩,
  ⟨17, 20, 25, 3073560, 3085720⟩,
  ⟨4, 21, 28, 24390, 46470⟩,
  ⟨16, 21, 28, 50822, 62662⟩,
  ⟨4, 21, 28, 1024390, 1046470⟩,
  ⟨16, 21, 28, 1050822, 1062662⟩,
  ⟨4, 21, 28, 2024390, 2046470⟩,
  ⟨16, 21, 28, 2050822, 2062662⟩,
  ⟨4, 21, 28, 3024390, 3046470⟩,
  ⟨16, 21, 28, 3050822, 3062662⟩,
  ⟨36, 21, 26, 3043662, 3055502⟩,
  ⟨38, 21, 27, 3034710, 3046550⟩,
  ⟨5, 21, 12, 26120, 28328⟩,
  ⟨9, 21, 12, 31120, 33328⟩,
  ⟨37, 21, 12, 55328, 56512⟩,
  ⟨5, 21, 12, 1026120, 1028328⟩,
  ⟨9, 21, 12, 1031120, 1033328⟩,
  ⟨39, 21, 12, 1053280, 1055488⟩,
  ⟨5, 21, 12, 2026120, 2028328⟩,
  ⟨9, 21, 12, 2031120, 2033328⟩,
  ⟨37, 21, 12, 2055328, 2056512⟩,
  ⟨5, 21, 12, 3026120, 3028328⟩,
  ⟨9, 21, 12, 3031120, 3033328⟩,
  ⟨43, 21, 20, 63976, 76136⟩,
  ⟨43, 21, 20, 563976, 576136⟩,
  ⟨43, 21, 20, 1063976, 1076136⟩,
  ⟨43, 21, 20, 1563976, 1576136⟩,
  ⟨43, 21, 20, 2063976, 2076136⟩,
  ⟨43, 21, 20, 2563976, 2576136⟩,
  ⟨43, 21, 20, 3063976, 3076136⟩,
  ⟨43, 21, 20, 3563976, 3576136⟩,
  ⟨8, 21, 29, 29390, 51470⟩,
  ⟨8, 21, 29, 1029390, 1051470⟩,
  ⟨8, 21, 29, 2029390, 2051470⟩,
  ⟨8, 21, 29, 3029390, 3051470⟩,
  ⟨11, 2, 0, 1000, 3208⟩,
  ⟨4, 2, 0, 3208, 5416⟩,
  ⟨2, 2, 0, 5416, 7624⟩
]
def windows2 : List AutoTSN.Window := [
  ⟨8, 2, 0, 8208, 10416⟩,
  ⟨0, 2, 0, 10416, 12624⟩,
  ⟨22, 2, 0, 12624, 13808⟩,
  ⟨6, 2, 0, 15416, 17624⟩,
  ⟨19, 2, 0, 17624, 25784⟩,
  ⟨26, 2, 0, 26576, 27760⟩,
  ⟨17, 2, 0, 27760, 39920⟩,
  ⟨24, 2, 0, 39920, 41104⟩,
  ⟨46, 2, 0, 43920, 52080⟩,
  ⟨32, 2, 0, 52080, 53264⟩,
  ⟨30, 2, 0, 999816, 1001000⟩,
  ⟨11, 2, 0, 1001000, 1003208⟩,
  ⟨4, 2, 0, 1003208, 1005416⟩,
  ⟨2, 2, 0, 1005416, 1007624⟩,
  ⟨8, 2, 0, 1008208, 1010416⟩,
  ⟨0, 2, 0, 1010416, 1012624⟩,
  ⟨6, 2, 0, 1015416, 1017624⟩,
  ⟨34, 2, 0, 1017624, 1018808⟩,
  ⟨28, 2, 0, 1026576, 1027760⟩,
  ⟨17, 2, 0, 1027760, 1039920⟩,
  ⟨11, 2, 0, 2001000, 2003208⟩,
  ⟨4, 2, 0, 2003208, 2005416⟩,
  ⟨2, 2, 0, 2005416, 2007624⟩,
  ⟨8, 2, 0, 2008208, 2010416⟩,
  ⟨0, 2, 0, 2010416, 2012624⟩,
  ⟨6, 2, 0, 2015416, 2017624⟩,
  ⟨17, 2, 0, 2027760, 2039920⟩,
  ⟨11, 2, 0, 3001000, 3003208⟩,
  ⟨4, 2, 0, 3003208, 3005416⟩,
  ⟨2, 2, 0, 3005416, 3007624⟩,
  ⟨8, 2, 0, 3008208, 3010416⟩,
  ⟨0, 2, 0, 3010416, 3012624⟩,
  ⟨6, 2, 0, 3015416, 3017624⟩,
  ⟨38, 2, 0, 3017624, 3018808⟩,
  ⟨36, 2, 0, 3026576, 3027760⟩,
  ⟨17, 2, 0, 3027760, 3039920⟩,
  ⟨18, 25, 20, 36254, 40510⟩,
  ⟨20, 25, 20, 40510, 48670⟩,
  ⟨18, 25, 20, 1036254, 1040510⟩,
  ⟨18, 25, 20, 2036254, 2040510⟩,
  ⟨18, 25, 20, 3036254, 3040510⟩,
  ⟨7, 7, 1, 21696, 43776⟩,
  ⟨7, 7, 1, 1021696, 1043776⟩,
  ⟨7, 7, 1, 2021696, 2043776⟩,
  ⟨7, 7, 1, 3021696, 3043776⟩,
  ⟨9, 29, 21, 6000, 28080⟩,
  ⟨9, 29, 21, 1006000, 1028080⟩,
  ⟨9, 29, 21, 2006000, 2028080⟩,
  ⟨9, 29, 21, 3006000, 3028080⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1 ++ windows2

def ports0 : List AutoTSN.Port := [
  -- BCU-1-p0
  { src := 8, dst := 1, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 23080, 128⟩, ⟨23080, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1023080, 128⟩, ⟨1023080, 1877640, 127⟩, ⟨1877640, 2001000, 0⟩, ⟨2001000, 2023080, 128⟩, ⟨2023080, 2877640, 127⟩, ⟨2877640, 3001000, 0⟩, ⟨3001000, 3023080, 128⟩, ⟨3023080, 3877640, 127⟩, ⟨3877640, 4000000, 0⟩] },
  -- BCU-2-p0
  { src := 18, dst := 12, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 23080, 128⟩, ⟨23080, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1023080, 128⟩, ⟨1023080, 1877640, 127⟩, ⟨1877640, 2001000, 0⟩, ⟨2001000, 2023080, 128⟩, ⟨2023080, 2877640, 127⟩, ⟨2877640, 3001000, 0⟩, ⟨3001000, 3023080, 128⟩, ⟨3023080, 3877640, 127⟩, ⟨3877640, 4000000, 0⟩] },
  -- BCU-3-p0
  { src := 28, dst := 21, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 23080, 128⟩, ⟨23080, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1023080, 128⟩, ⟨1023080, 1877640, 127⟩, ⟨1877640, 2001000, 0⟩, ⟨2001000, 2023080, 128⟩, ⟨2023080, 2877640, 127⟩, ⟨2877640, 3001000, 0⟩, ⟨3001000, 3023080, 128⟩, ⟨3023080, 3877640, 127⟩, ⟨3877640, 4000000, 0⟩] },
  -- CAM-1-p0
  { src := 6, dst := 1, base := 0, entries := [⟨0, 24280, 127⟩, ⟨24280, 36616, 0⟩, ⟨36616, 48776, 128⟩, ⟨48776, 524280, 127⟩, ⟨524280, 536616, 0⟩, ⟨536616, 560936, 128⟩, ⟨560936, 1024280, 127⟩, ⟨1024280, 1036616, 0⟩, ⟨1036616, 1048776, 128⟩, ⟨1048776, 1524280, 127⟩, ⟨1524280, 1536616, 0⟩, ⟨1536616, 1548776, 128⟩, ⟨1548776, 2024280, 127⟩, ⟨2024280, 2036616, 0⟩, ⟨2036616, 2048776, 128⟩, ⟨2048776, 2524280, 127⟩, ⟨2524280, 2536616, 0⟩, ⟨2536616, 2560936, 128⟩, ⟨2560936, 3024280, 127⟩, ⟨3024280, 3036616, 0⟩, ⟨3036616, 3048776, 128⟩, ⟨3048776, 3524280, 127⟩, ⟨3524280, 3536616, 0⟩, ⟨3536616, 3548776, 128⟩, ⟨3548776, 4000000, 127⟩] },
  -- CAM-3-p0
  { src := 30, dst := 21, base := 0, entries := [⟨0, 36440, 127⟩, ⟨36440, 48776, 0⟩, ⟨48776, 60936, 128⟩, ⟨60936, 536440, 127⟩, ⟨536440, 548776, 0⟩, ⟨548776, 560936, 128⟩, ⟨560936, 1036440, 127⟩, ⟨1036440, 1048776, 0⟩, ⟨1048776, 1060936, 128⟩, ⟨1060936, 1536440, 127⟩, ⟨1536440, 1548776, 0⟩, ⟨1548776, 1560936, 128⟩, ⟨1560936, 2036440, 127⟩, ⟨2036440, 2048776, 0⟩, ⟨2048776, 2060936, 128⟩, ⟨2060936, 2536440, 127⟩, ⟨2536440, 2548776, 0⟩, ⟨2548776, 2560936, 128⟩, ⟨2560936, 3036440, 127⟩, ⟨3036440, 3048776, 0⟩, ⟨3048776, 3060936, 128⟩, ⟨3060936, 3536440, 127⟩, ⟨3536440, 3548776, 0⟩, ⟨3548776, 3560936, 128⟩, ⟨3560936, 4000000, 127⟩] },
  -- DCU-1L-p1
  { src := 5, dst := 0, base := 0, entries := [⟨0, 78310, 0⟩, ⟨78310, 90150, 128⟩, ⟨90150, 1954950, 127⟩, ⟨1954950, 2078310, 0⟩, ⟨2078310, 2090150, 128⟩, ⟨2090150, 3954950, 127⟩, ⟨3954950, 4000000, 0⟩] },
  -- DCU-1R-p0
  { src := 10, dst := 1, base := 0, entries := [⟨0, 64096, 0⟩, ⟨64096, 75936, 128⟩, ⟨75936, 1940736, 127⟩, ⟨1940736, 2064096, 0⟩, ⟨2064096, 2075936, 128⟩, ⟨2075936, 3940736, 127⟩, ⟨3940736, 4000000, 0⟩] },
  -- DCU-2L-p1
  { src := 16, dst := 11, base := 0, entries := [⟨0, 1676, 0⟩, ⟨1676, 13516, 128⟩, ⟨13516, 1878316, 127⟩, ⟨1878316, 2001676, 0⟩, ⟨2001676, 2013516, 128⟩, ⟨2013516, 3878316, 127⟩, ⟨3878316, 4000000, 0⟩] },
  -- DCU-2R-p0
  { src := 19, dst := 12, base := 0, entries := [⟨0, 54772, 0⟩, ⟨54772, 66612, 128⟩, ⟨66612, 1931412, 127⟩, ⟨1931412, 2054772, 0⟩, ⟨2054772, 2066612, 128⟩, ⟨2066612, 3931412, 127⟩, ⟨3931412, 4000000, 0⟩] },
  -- DCU-3L-p1
  { src := 22, dst := 20, base := 0, entries := [⟨0, 49662, 0⟩, ⟨49662, 61502, 128⟩, ⟨61502, 1926302, 127⟩, ⟨1926302, 2049662, 0⟩, ⟨2049662, 2061502, 128⟩, ⟨2061502, 3926302, 127⟩, ⟨3926302, 4000000, 0⟩] },
  -- DCU-3R-p0
  { src := 26, dst := 21, base := 0, entries := [⟨0, 40448, 0⟩, ⟨40448, 52288, 128⟩, ⟨52288, 1917088, 127⟩, ⟨1917088, 2040448, 0⟩, ⟨2040448, 2052288, 128⟩, ⟨2052288, 3917088, 127⟩, ⟨3917088, 4000000, 0⟩] },
  -- DMI-1-p1
  { src := 4, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 13448, 0⟩, ⟨13448, 25288, 128⟩, ⟨25288, 1877640, 127⟩, ⟨1877640, 2001000, 0⟩, ⟨2001000, 2012840, 128⟩, ⟨2012840, 2013448, 0⟩, ⟨2013448, 2025288, 128⟩, ⟨2025288, 3877640, 127⟩, ⟨3877640, 4000000, 0⟩] },
  -- ETCS-1-p1
  { src := 3, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 140200, 128⟩, ⟨140200, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1058600, 128⟩, ⟨1058600, 1877640, 127⟩, ⟨1877640, 2001000, 0⟩, ⟨2001000, 2140200, 128⟩, ⟨2140200, 2877640, 127⟩, ⟨2877640, 3001000, 0⟩, ⟨3001000, 3058600, 128⟩, ⟨3058600, 3877640, 127⟩, ⟨3877640, 4000000, 0⟩] },
  -- HVAC-1-p0
  { src := 9, dst := 1, base := 0, entries := [⟨0, 2915496, 127⟩, ⟨2915496, 3038856, 0⟩, ⟨3038856, 3060936, 128⟩, ⟨3060936, 4000000, 127⟩] },
  -- HVAC-2-p0
  { src := 17, dst := 12, base := 0, entries := [⟨0, 67484, 0⟩, ⟨67484, 89564, 128⟩, ⟨89564, 3944124, 127⟩, ⟨3944124, 4000000, 0⟩] },
  -- HVAC-3-p0
  { src := 27, dst := 21, base := 0, entries := [⟨0, 904800, 127⟩, ⟨904800, 1028160, 0⟩, ⟨1028160, 1050240, 128⟩, ⟨1050240, 4000000, 127⟩] },
  -- RAD-2-p1
  { src := 14, dst := 11, base := 0, entries := [⟨0, 42610, 127⟩, ⟨42610, 54946, 0⟩, ⟨54946, 67106, 128⟩, ⟨67106, 73498, 0⟩, ⟨73498, 77754, 128⟩, ⟨77754, 2042610, 127⟩, ⟨2042610, 2054946, 0⟩, ⟨2054946, 2067106, 128⟩, ⟨2067106, 4000000, 127⟩] },
  -- SRV-2-p1
  { src := 13, dst := 11, base := 0, entries := [⟨0, 8604, 0⟩, ⟨8604, 32924, 128⟩, ⟨32924, 1996268, 127⟩, ⟨1996268, 2008604, 0⟩, ⟨2008604, 2032924, 128⟩, ⟨2032924, 3996268, 127⟩, ⟨3996268, 4000000, 0⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- SW-1A-p1
  { src := 0, dst := 5, base := 0, entries := [⟨0, 16848, 0⟩, ⟨16848, 28688, 128⟩, ⟨28688, 3893488, 127⟩, ⟨3893488, 4000000, 0⟩] },
  -- SW-1A-p4
  { src := 0, dst := 4, base := 0, entries := [⟨0, 28824, 0⟩, ⟨28824, 110424, 128⟩, ⟨110424, 143240, 0⟩, ⟨143240, 224840, 128⟩, ⟨224840, 455806, 127⟩, ⟨455806, 579166, 0⟩, ⟨579166, 700766, 128⟩, ⟨700766, 2019880, 127⟩, ⟨2019880, 2143240, 0⟩, ⟨2143240, 2224840, 128⟩, ⟨2224840, 2455806, 127⟩, ⟨2455806, 2579166, 0⟩, ⟨2579166, 2700766, 128⟩, ⟨2700766, 3905464, 127⟩, ⟨3905464, 4000000, 0⟩] },
  -- SW-1A-p0
  { src := 0, dst := 3, base := 0, entries := [⟨0, 6248, 0⟩, ⟨6248, 40168, 128⟩, ⟨40168, 882888, 127⟩, ⟨882888, 1006248, 0⟩, ⟨1006248, 1028328, 128⟩, ⟨1028328, 1882888, 127⟩, ⟨1882888, 2006248, 0⟩, ⟨2006248, 2040168, 128⟩, ⟨2040168, 2882888, 127⟩, ⟨2882888, 3006248, 0⟩, ⟨3006248, 3028328, 128⟩, ⟨3028328, 3882888, 127⟩, ⟨3882888, 4000000, 0⟩] },
  -- SW-1A-p6
  { src := 0, dst := 1, base := 0, entries := [⟨0, 10664, 0⟩, ⟨10664, 12872, 128⟩, ⟨12872, 15664, 0⟩, ⟨15664, 17872, 128⟩, ⟨17872, 20664, 0⟩, ⟨20664, 22872, 128⟩, ⟨22872, 30800, 0⟩, ⟨30800, 31984, 128⟩, ⟨31984, 44144, 0⟩, ⟨44144, 45328, 128⟩, ⟨45328, 49800, 0⟩, ⟨49800, 50984, 128⟩, ⟨50984, 56304, 0⟩, ⟨56304, 57488, 128⟩, ⟨57488, 61640, 0⟩, ⟨61640, 62824, 128⟩, ⟨62824, 991704, 127⟩, ⟨991704, 1004040, 0⟩, ⟨1004040, 1005224, 128⟩, ⟨1005224, 1010664, 0⟩, ⟨1010664, 1012872, 128⟩, ⟨1012872, 1015664, 0⟩, ⟨1015664, 1017872, 128⟩, ⟨1017872, 1020664, 0⟩, ⟨1020664, 1022872, 128⟩, ⟨1022872, 1037464, 127⟩, ⟨1037464, 1049800, 0⟩, ⟨1049800, 1050984, 128⟩, ⟨1050984, 1061640, 0⟩, ⟨1061640, 1062824, 128⟩, ⟨1062824, 1998328, 127⟩, ⟨1998328, 2010664, 0⟩, ⟨2010664, 2012872, 128⟩, ⟨2012872, 2015664, 0⟩, ⟨2015664, 2017872, 128⟩, ⟨2017872, 2020664, 0⟩, ⟨2020664, 2022872, 128⟩, ⟨2022872, 2037464, 127⟩, ⟨2037464, 2049800, 0⟩, ⟨2049800, 2050984, 128⟩, ⟨2050984, 2061640, 0⟩, ⟨2061640, 2062824, 128⟩, ⟨2062824, 2998328, 127⟩, ⟨2998328, 3010664, 0⟩, ⟨3010664, 3012872, 128⟩, ⟨3012872, 3015664, 0⟩, ⟨3015664, 3017872, 128⟩, ⟨3017872, 3020664, 0⟩, ⟨3020664, 3022872, 128⟩, ⟨3022872, 3037464, 127⟩, ⟨3037464, 3049800, 0⟩, ⟨3049800, 3050984, 128⟩, ⟨3050984, 3061640, 0⟩, ⟨3061640, 3062824, 128⟩, ⟨3062824, 3998328, 127⟩, ⟨3998328, 4000000, 0⟩] },
  -- SW-1A-p5
  { src := 0, dst := 11, base := 0, entries := [⟨0, 8456, 0⟩, ⟨8456, 10664, 128⟩, ⟨10664, 13456, 0⟩, ⟨13456, 15664, 128⟩, ⟨15664, 25624, 127⟩, ⟨25624, 37960, 0⟩, ⟨37960, 39144, 128⟩, ⟨39144, 42960, 0⟩, ⟨42960, 63280, 128⟩, ⟨63280, 67006, 0⟩, ⟨67006, 79166, 128⟩, ⟨79166, 554670, 127⟩, ⟨554670, 567006, 0⟩, ⟨567006, 579166, 128⟩, ⟨579166, 996120, 127⟩, ⟨996120, 1008456, 0⟩, ⟨1008456, 1010664, 128⟩, ⟨1010664, 1013456, 0⟩, ⟨1013456, 1015664, 128⟩, ⟨1015664, 1021848, 0⟩, ⟨1021848, 1023032, 128⟩, ⟨1023032, 1030800, 0⟩, ⟨1030800, 1031984, 128⟩, ⟨1031984, 1037960, 0⟩, ⟨1037960, 1039144, 128⟩, ⟨1039144, 1042960, 0⟩, ⟨1042960, 1055120, 128⟩, ⟨1055120, 1067006, 0⟩, ⟨1067006, 1079166, 128⟩, ⟨1079166, 1554670, 127⟩, ⟨1554670, 1567006, 0⟩, ⟨1567006, 1579166, 128⟩, ⟨1579166, 1996120, 127⟩, ⟨1996120, 2008456, 0⟩, ⟨2008456, 2010664, 128⟩, ⟨2010664, 2013456, 0⟩, ⟨2013456, 2015664, 128⟩, ⟨2015664, 2025624, 127⟩, ⟨2025624, 2037960, 0⟩, ⟨2037960, 2039144, 128⟩, ⟨2039144, 2042960, 0⟩, ⟨2042960, 2055120, 128⟩, ⟨2055120, 2067006, 0⟩, ⟨2067006, 2079166, 128⟩, ⟨2079166, 2554670, 127⟩, ⟨2554670, 2567006, 0⟩, ⟨2567006, 2579166, 128⟩, ⟨2579166, 2996120, 127⟩, ⟨2996120, 3008456, 0⟩, ⟨3008456, 3010664, 128⟩, ⟨3010664, 3013456, 0⟩, ⟨3013456, 3015664, 128⟩, ⟨3015664, 3021848, 0⟩, ⟨3021848, 3023032, 128⟩, ⟨3023032, 3030800, 0⟩, ⟨3030800, 3031984, 128⟩, ⟨3031984, 3037960, 0⟩, ⟨3037960, 3039144, 128⟩, ⟨3039144, 3042960, 0⟩, ⟨3042960, 3055120, 128⟩, ⟨3055120, 3067006, 0⟩, ⟨3067006, 3079166, 128⟩, ⟨3079166, 3554670, 127⟩, ⟨3554670, 3567006, 0⟩, ⟨3567006, 3579166, 128⟩, ⟨3579166, 3996120, 127⟩, ⟨3996120, 4000000, 0⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- SW-1A-p7
  { src := 0, dst := 2, base := 0, entries := [⟨0, 3544, 127⟩, ⟨3544, 15880, 0⟩, ⟨15880, 17064, 128⟩, ⟨17064, 20880, 0⟩, ⟨20880, 22064, 128⟩, ⟨22064, 26120, 0⟩, ⟨26120, 28328, 128⟩, ⟨28328, 31358, 0⟩, ⟨31358, 33566, 128⟩, ⟨33566, 36706, 0⟩, ⟨36706, 38914, 128⟩, ⟨38914, 42054, 0⟩, ⟨42054, 44262, 128⟩, ⟨44262, 47054, 0⟩, ⟨47054, 49262, 128⟩, ⟨49262, 52054, 0⟩, ⟨52054, 54262, 128⟩, ⟨54262, 58342, 0⟩, ⟨58342, 62598, 128⟩, ⟨62598, 68190, 0⟩, ⟨68190, 69374, 128⟩, ⟨69374, 73190, 0⟩, ⟨73190, 74374, 128⟩, ⟨74374, 78190, 0⟩, ⟨78190, 79374, 128⟩, ⟨79374, 83190, 0⟩, ⟨83190, 84374, 128⟩, ⟨84374, 88190, 0⟩, ⟨88190, 92446, 128⟩, ⟨92446, 93190, 0⟩, ⟨93190, 94374, 128⟩, ⟨94374, 103190, 0⟩, ⟨103190, 105398, 128⟩, ⟨105398, 1013784, 127⟩, ⟨1013784, 1026120, 0⟩, ⟨1026120, 1028328, 128⟩, ⟨1028328, 1031358, 0⟩, ⟨1031358, 1033566, 128⟩, ⟨1033566, 1036706, 0⟩, ⟨1036706, 1038914, 128⟩, ⟨1038914, 1042054, 0⟩, ⟨1042054, 1044262, 128⟩, ⟨1044262, 1047054, 0⟩, ⟨1047054, 1049262, 128⟩, ⟨1049262, 1052054, 0⟩, ⟨1052054, 1054262, 128⟩, ⟨1054262, 1058342, 0⟩, ⟨1058342, 1062598, 128⟩, ⟨1062598, 1069214, 0⟩, ⟨1069214, 1071422, 128⟩, ⟨1071422, 2003544, 127⟩, ⟨2003544, 2015880, 0⟩, ⟨2015880, 2017064, 128⟩, ⟨2017064, 2020880, 0⟩, ⟨2020880, 2022064, 128⟩, ⟨2022064, 2026120, 0⟩, ⟨2026120, 2028328, 128⟩, ⟨2028328, 2031358, 0⟩, ⟨2031358, 2033566, 128⟩, ⟨2033566, 2036706, 0⟩, ⟨2036706, 2038914, 128⟩, ⟨2038914, 2042054, 0⟩, ⟨2042054, 2044262, 128⟩, ⟨2044262, 2047054, 0⟩, ⟨2047054, 2049262, 128⟩, ⟨2049262, 2052054, 0⟩, ⟨2052054, 2054262, 128⟩, ⟨2054262, 2058342, 0⟩, ⟨2058342, 2062598, 128⟩, ⟨2062598, 2068190, 0⟩, ⟨2068190, 2069374, 128⟩, ⟨2069374, 2073190, 0⟩, ⟨2073190, 2074374, 128⟩, ⟨2074374, 2078190, 0⟩, ⟨2078190, 2079374, 128⟩, ⟨2079374, 2083190, 0⟩, ⟨2083190, 2084374, 128⟩, ⟨2084374, 2093190, 0⟩, ⟨2093190, 2094374, 128⟩, ⟨2094374, 3013784, 127⟩, ⟨3013784, 3026120, 0⟩, ⟨3026120, 3028328, 128⟩, ⟨3028328, 3031358, 0⟩, ⟨3031358, 3033566, 128⟩, ⟨3033566, 3036706, 0⟩, ⟨3036706, 3038914, 128⟩, ⟨3038914, 3042054, 0⟩, ⟨3042054, 3044262, 128⟩, ⟨3044262, 3047054, 0⟩, ⟨3047054, 3049262, 128⟩, ⟨3049262, 3052054, 0⟩, ⟨3052054, 3054262, 128⟩, ⟨3054262, 3058342, 0⟩, ⟨3058342, 3062598, 128⟩, ⟨3062598, 3069214, 0⟩, ⟨3069214, 3071422, 128⟩, ⟨3071422, 4000000, 127⟩] },
  -- SW-1B-p6
  { src := 1, dst := 8, base := 0, entries := [⟨0, 20902, 0⟩, ⟨20902, 42982, 128⟩, ⟨42982, 65854, 0⟩, ⟨65854, 77694, 128⟩, ⟨77694, 897542, 127⟩, ⟨897542, 1020902, 0⟩, ⟨1020902, 1042982, 128⟩, ⟨1042982, 1065854, 0⟩, ⟨1065854, 1077694, 128⟩, ⟨1077694, 1897542, 127⟩, ⟨1897542, 2020902, 0⟩, ⟨2020902, 2042982, 128⟩, ⟨2042982, 2065854, 0⟩, ⟨2065854, 2077694, 128⟩, ⟨2077694, 2897542, 127⟩, ⟨2897542, 3020902, 0⟩, ⟨3020902, 3042982, 128⟩, ⟨3042982, 3065854, 0⟩, ⟨3065854, 3077694, 128⟩, ⟨3077694, 3897542, 127⟩, ⟨3897542, 4000000, 0⟩] },
  -- SW-1B-p5
  { src := 1, dst := 10, base := 0, entries := [⟨0, 48358, 0⟩, ⟨48358, 60198, 128⟩, ⟨60198, 3924998, 127⟩, ⟨3924998, 4000000, 0⟩] },
  -- SW-1B-p10
  { src := 1, dst := 9, base := 0, entries := [⟨0, 35014, 0⟩, ⟨35014, 46854, 128⟩, ⟨46854, 3911654, 127⟩, ⟨3911654, 4000000, 0⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- SW-1B-p4
  { src := 1, dst := 0, base := 0, entries := [⟨0, 13784, 127⟩, ⟨13784, 26120, 0⟩, ⟨26120, 28328, 128⟩, ⟨28328, 31468, 0⟩, ⟨31468, 33676, 128⟩, ⟨33676, 36816, 0⟩, ⟨36816, 39024, 128⟩, ⟨39024, 41816, 0⟩, ⟨41816, 44024, 128⟩, ⟨44024, 46816, 0⟩, ⟨46816, 49024, 128⟩, ⟨49024, 51816, 0⟩, ⟨51816, 65160, 128⟩, ⟨65160, 73976, 0⟩, ⟨73976, 75160, 128⟩, ⟨75160, 78976, 0⟩, ⟨78976, 80160, 128⟩, ⟨80160, 85616, 127⟩, ⟨85616, 97952, 0⟩, ⟨97952, 100160, 128⟩, ⟨100160, 539480, 127⟩, ⟨539480, 551816, 0⟩, ⟨551816, 576136, 128⟩, ⟨576136, 1013784, 127⟩, ⟨1013784, 1026120, 0⟩, ⟨1026120, 1028328, 128⟩, ⟨1028328, 1031468, 0⟩, ⟨1031468, 1033676, 128⟩, ⟨1033676, 1036816, 0⟩, ⟨1036816, 1039024, 128⟩, ⟨1039024, 1041816, 0⟩, ⟨1041816, 1044024, 128⟩, ⟨1044024, 1046816, 0⟩, ⟨1046816, 1049024, 128⟩, ⟨1049024, 1051816, 0⟩, ⟨1051816, 1066184, 128⟩, ⟨1066184, 1539480, 127⟩, ⟨1539480, 1551816, 0⟩, ⟨1551816, 1563976, 128⟩, ⟨1563976, 2013784, 127⟩, ⟨2013784, 2026120, 0⟩, ⟨2026120, 2028328, 128⟩, ⟨2028328, 2031468, 0⟩, ⟨2031468, 2033676, 128⟩, ⟨2033676, 2036816, 0⟩, ⟨2036816, 2039024, 128⟩, ⟨2039024, 2041816, 0⟩, ⟨2041816, 2044024, 128⟩, ⟨2044024, 2046816, 0⟩, ⟨2046816, 2049024, 128⟩, ⟨2049024, 2051816, 0⟩, ⟨2051816, 2065160, 128⟩, ⟨2065160, 2073976, 0⟩, ⟨2073976, 2075160, 128⟩, ⟨2075160, 2078976, 0⟩, ⟨2078976, 2080160, 128⟩, ⟨2080160, 2539480, 127⟩, ⟨2539480, 2551816, 0⟩, ⟨2551816, 2576136, 128⟩, ⟨2576136, 3013784, 127⟩, ⟨3013784, 3026120, 0⟩, ⟨3026120, 3028328, 128⟩, ⟨3028328, 3031468, 0⟩, ⟨3031468, 3033676, 128⟩, ⟨3033676, 3036816, 0⟩, ⟨3036816, 3039024, 128⟩, ⟨3039024, 3041816, 0⟩, ⟨3041816, 3044024, 128⟩, ⟨3044024, 3046816, 0⟩, ⟨3046816, 3049024, 128⟩, ⟨3049024, 3051816, 0⟩, ⟨3051816, 3066184, 128⟩, ⟨3066184, 3539480, 127⟩, ⟨3539480, 3551816, 0⟩, ⟨3551816, 3563976, 128⟩, ⟨3563976, 4000000, 127⟩] },
  -- SW-1B-p1
  { src := 1, dst := 12, base := 0, entries := [⟨0, 3566, 127⟩, ⟨3566, 15902, 0⟩, ⟨15902, 18110, 128⟩, ⟨18110, 41678, 127⟩, ⟨41678, 54014, 0⟩, ⟨54014, 55198, 128⟩, ⟨55198, 60518, 0⟩, ⟨60518, 61702, 128⟩, ⟨61702, 995918, 127⟩, ⟨995918, 1008254, 0⟩, ⟨1008254, 1009438, 128⟩, ⟨1009438, 1015902, 0⟩, ⟨1015902, 1018110, 128⟩, ⟨1018110, 1041678, 127⟩, ⟨1041678, 1054014, 0⟩, ⟨1054014, 1055198, 128⟩, ⟨1055198, 2003566, 127⟩, ⟨2003566, 2015902, 0⟩, ⟨2015902, 2018110, 128⟩, ⟨2018110, 2041678, 127⟩, ⟨2041678, 2054014, 0⟩, ⟨2054014, 2055198, 128⟩, ⟨2055198, 3003566, 127⟩, ⟨3003566, 3015902, 0⟩, ⟨3015902, 3018110, 128⟩, ⟨3018110, 3041678, 127⟩, ⟨3041678, 3054014, 0⟩, ⟨3054014, 3055198, 128⟩, ⟨3055198, 4000000, 127⟩] },
  -- SW-1B-p2
  { src := 1, dst := 7, base := 0, entries := [⟨0, 25902, 0⟩, ⟨25902, 47982, 128⟩, ⟨47982, 902542, 127⟩, ⟨902542, 1025902, 0⟩, ⟨1025902, 1047982, 128⟩, ⟨1047982, 1902542, 127⟩, ⟨1902542, 2025902, 0⟩, ⟨2025902, 2047982, 128⟩, ⟨2047982, 2902542, 127⟩, ⟨2902542, 3025902, 0⟩, ⟨3025902, 3047982, 128⟩, ⟨3047982, 3902542, 127⟩, ⟨3902542, 4000000, 0⟩] },
  -- SW-2A-p1
  { src := 11, dst := 16, base := 0, entries := [⟨0, 911764, 127⟩, ⟨911764, 1035124, 0⟩, ⟨1035124, 1046964, 128⟩, ⟨1046964, 4000000, 127⟩] },
  -- SW-2A-p4
  { src := 11, dst := 15, base := 0, entries := [⟨0, 35964, 0⟩, ⟨35964, 157564, 128⟩, ⟨157564, 1912604, 127⟩, ⟨1912604, 2035964, 0⟩, ⟨2035964, 2157564, 128⟩, ⟨2157564, 3912604, 127⟩, ⟨3912604, 4000000, 0⟩] },
  -- SW-2A-p0
  { src := 11, dst := 14, base := 0, entries := [⟨0, 54084, 127⟩, ⟨54084, 66420, 0⟩, ⟨66420, 74580, 128⟩, ⟨74580, 4000000, 127⟩] },
  -- SW-2A-p3
  { src := 11, dst := 13, base := 0, entries := [⟨0, 57810, 127⟩, ⟨57810, 70146, 0⟩, ⟨70146, 106626, 128⟩, ⟨106626, 569970, 127⟩, ⟨569970, 582306, 0⟩, ⟨582306, 606626, 128⟩, ⟨606626, 1069970, 127⟩, ⟨1069970, 1082306, 0⟩, ⟨1082306, 1106626, 128⟩, ⟨1106626, 1569970, 127⟩, ⟨1569970, 1582306, 0⟩, ⟨1582306, 1606626, 128⟩, ⟨1606626, 2057810, 127⟩, ⟨2057810, 2070146, 0⟩, ⟨2070146, 2106626, 128⟩, ⟨2106626, 2569970, 127⟩, ⟨2569970, 2582306, 0⟩, ⟨2582306, 2606626, 128⟩, ⟨2606626, 3069970, 127⟩, ⟨3069970, 3082306, 0⟩, ⟨3082306, 3106626, 128⟩, ⟨3106626, 3569970, 127⟩, ⟨3569970, 3582306, 0⟩, ⟨3582306, 3606626, 128⟩, ⟨3606626, 4000000, 127⟩] },
  -- SW-2A-p7
  { src := 11, dst := 0, base := 0, entries := [⟨0, 4220, 127⟩, ⟨4220, 16556, 0⟩, ⟨16556, 17740, 128⟩, ⟨17740, 38610, 127⟩, ⟨38610, 50946, 0⟩, ⟨50946, 55202, 128⟩, ⟨55202, 56530, 127⟩, ⟨56530, 68866, 0⟩, ⟨68866, 70050, 128⟩, ⟨70050, 80794, 0⟩, ⟨80794, 85050, 128⟩, ⟨85050, 1038610, 127⟩, ⟨1038610, 1050946, 0⟩, ⟨1050946, 1055202, 128⟩, ⟨1055202, 2004220, 127⟩, ⟨2004220, 2016556, 0⟩, ⟨2016556, 2017740, 128⟩, ⟨2017740, 2038610, 127⟩, ⟨2038610, 2050946, 0⟩, ⟨2050946, 2055202, 128⟩, ⟨2055202, 2056530, 127⟩, ⟨2056530, 2068866, 0⟩, ⟨2068866, 2070050, 128⟩, ⟨2070050, 3038610, 127⟩, ⟨3038610, 3050946, 0⟩, ⟨3050946, 3055202, 128⟩, ⟨3055202, 4000000, 127⟩] }
]
def ports4 : List AutoTSN.Port := [
  -- SW-2A-p5
  { src := 11, dst := 20, base := 0, entries := [⟨0, 1468, 127⟩, ⟨1468, 13804, 0⟩, ⟨13804, 16012, 128⟩, ⟨16012, 18804, 0⟩, ⟨18804, 21012, 128⟩, ⟨21012, 23804, 0⟩, ⟨23804, 35964, 128⟩, ⟨35964, 42284, 0⟩, ⟨42284, 43468, 128⟩, ⟨43468, 45924, 127⟩, ⟨45924, 58260, 0⟩, ⟨58260, 70420, 128⟩, ⟨70420, 1001468, 127⟩, ⟨1001468, 1013804, 0⟩, ⟨1013804, 1016012, 128⟩, ⟨1016012, 1018804, 0⟩, ⟨1018804, 1021012, 128⟩, ⟨1021012, 1026172, 0⟩, ⟨1026172, 1027356, 128⟩, ⟨1027356, 1029948, 127⟩, ⟨1029948, 1042284, 0⟩, ⟨1042284, 1043468, 128⟩, ⟨1043468, 1045924, 127⟩, ⟨1045924, 1058260, 0⟩, ⟨1058260, 1070420, 128⟩, ⟨1070420, 2001468, 127⟩, ⟨2001468, 2013804, 0⟩, ⟨2013804, 2016012, 128⟩, ⟨2016012, 2018804, 0⟩, ⟨2018804, 2021012, 128⟩, ⟨2021012, 2023804, 0⟩, ⟨2023804, 2035964, 128⟩, ⟨2035964, 2042284, 0⟩, ⟨2042284, 2043468, 128⟩, ⟨2043468, 2045924, 127⟩, ⟨2045924, 2058260, 0⟩, ⟨2058260, 2070420, 128⟩, ⟨2070420, 3001468, 127⟩, ⟨3001468, 3013804, 0⟩, ⟨3013804, 3016012, 128⟩, ⟨3016012, 3018804, 0⟩, ⟨3018804, 3021012, 128⟩, ⟨3021012, 3026172, 0⟩, ⟨3026172, 3027356, 128⟩, ⟨3027356, 3035124, 0⟩, ⟨3035124, 3036308, 128⟩, ⟨3036308, 3042284, 0⟩, ⟨3042284, 3043468, 128⟩, ⟨3043468, 3045924, 127⟩, ⟨3045924, 3058260, 0⟩, ⟨3058260, 3070420, 128⟩, ⟨3070420, 4000000, 127⟩] },
  -- SW-2B-p6
  { src := 12, dst := 18, base := 0, entries := [⟨0, 21250, 0⟩, ⟨21250, 43330, 128⟩, ⟨43330, 58338, 0⟩, ⟨58338, 70178, 128⟩, ⟨70178, 897890, 127⟩, ⟨897890, 1021250, 0⟩, ⟨1021250, 1043330, 128⟩, ⟨1043330, 1058338, 0⟩, ⟨1058338, 1070178, 128⟩, ⟨1070178, 1897890, 127⟩, ⟨1897890, 2021250, 0⟩, ⟨2021250, 2043330, 128⟩, ⟨2043330, 2058338, 0⟩, ⟨2058338, 2070178, 128⟩, ⟨2070178, 2897890, 127⟩, ⟨2897890, 3021250, 0⟩, ⟨3021250, 3043330, 128⟩, ⟨3043330, 3058338, 0⟩, ⟨3058338, 3070178, 128⟩, ⟨3070178, 3897890, 127⟩, ⟨3897890, 4000000, 0⟩] },
  -- SW-2B-p10
  { src := 12, dst := 19, base := 0, entries := [⟨0, 889218, 127⟩, ⟨889218, 1012578, 0⟩, ⟨1012578, 1024418, 128⟩, ⟨1024418, 4000000, 127⟩] },
  -- SW-2B-p2
  { src := 12, dst := 17, base := 0, entries := [⟨0, 64842, 0⟩, ⟨64842, 76682, 128⟩, ⟨76682, 3941482, 127⟩, ⟨3941482, 4000000, 0⟩] },
  -- SW-2B-p7
  { src := 12, dst := 1, base := 0, entries := [⟨0, 13784, 127⟩, ⟨13784, 26120, 0⟩, ⟨26120, 28328, 128⟩, ⟨28328, 31468, 0⟩, ⟨31468, 33676, 128⟩, ⟨33676, 36468, 0⟩, ⟨36468, 38676, 128⟩, ⟨38676, 47316, 127⟩, ⟨47316, 59652, 0⟩, ⟨59652, 60836, 128⟩, ⟨60836, 69652, 0⟩, ⟨69652, 70836, 128⟩, ⟨70836, 80268, 127⟩, ⟨80268, 92604, 0⟩, ⟨92604, 94812, 128⟩, ⟨94812, 1013784, 127⟩, ⟨1013784, 1026120, 0⟩, ⟨1026120, 1028328, 128⟩, ⟨1028328, 1031468, 0⟩, ⟨1031468, 1033676, 128⟩, ⟨1033676, 1036468, 0⟩, ⟨1036468, 1038676, 128⟩, ⟨1038676, 1046292, 127⟩, ⟨1046292, 1058628, 0⟩, ⟨1058628, 1060836, 128⟩, ⟨1060836, 2013784, 127⟩, ⟨2013784, 2026120, 0⟩, ⟨2026120, 2028328, 128⟩, ⟨2028328, 2031468, 0⟩, ⟨2031468, 2033676, 128⟩, ⟨2033676, 2036468, 0⟩, ⟨2036468, 2038676, 128⟩, ⟨2038676, 2047316, 127⟩, ⟨2047316, 2059652, 0⟩, ⟨2059652, 2060836, 128⟩, ⟨2060836, 2069652, 0⟩, ⟨2069652, 2070836, 128⟩, ⟨2070836, 3013784, 127⟩, ⟨3013784, 3026120, 0⟩, ⟨3026120, 3028328, 128⟩, ⟨3028328, 3031468, 0⟩, ⟨3031468, 3033676, 128⟩, ⟨3033676, 3036468, 0⟩, ⟨3036468, 3038676, 128⟩, ⟨3038676, 4000000, 127⟩] },
  -- SW-3A-p3
  { src := 20, dst := 22, base := 0, entries := [⟨0, 907136, 127⟩, ⟨907136, 1030496, 0⟩, ⟨1030496, 1042336, 128⟩, ⟨1042336, 4000000, 127⟩] },
  -- SW-3A-p0
  { src := 20, dst := 23, base := 0, entries := [⟨0, 51710, 0⟩, ⟨51710, 133310, 128⟩, ⟨133310, 3928350, 127⟩, ⟨3928350, 4000000, 0⟩] },
  -- SW-3A-p4
  { src := 20, dst := 24, base := 0, entries := [⟨0, 39104, 0⟩, ⟨39104, 160704, 128⟩, ⟨160704, 1915744, 127⟩, ⟨1915744, 2039104, 0⟩, ⟨2039104, 2160704, 128⟩, ⟨2160704, 3915744, 127⟩, ⟨3915744, 4000000, 0⟩] },
  -- SW-3A-p7
  { src := 20, dst := 11, base := 0, entries := [⟨0, 31214, 127⟩, ⟨31214, 43550, 0⟩, ⟨43550, 47806, 128⟩, ⟨47806, 52206, 127⟩, ⟨52206, 64542, 0⟩, ⟨64542, 65726, 128⟩, ⟨65726, 66830, 127⟩, ⟨66830, 79166, 0⟩, ⟨79166, 91326, 128⟩, ⟨91326, 566830, 127⟩, ⟨566830, 579166, 0⟩, ⟨579166, 591326, 128⟩, ⟨591326, 1031214, 127⟩, ⟨1031214, 1043550, 0⟩, ⟨1043550, 1047806, 128⟩, ⟨1047806, 1066830, 127⟩, ⟨1066830, 1079166, 0⟩, ⟨1079166, 1091326, 128⟩, ⟨1091326, 1566830, 127⟩, ⟨1566830, 1579166, 0⟩, ⟨1579166, 1591326, 128⟩, ⟨1591326, 2031214, 127⟩, ⟨2031214, 2043550, 0⟩, ⟨2043550, 2047806, 128⟩, ⟨2047806, 2052206, 127⟩, ⟨2052206, 2064542, 0⟩, ⟨2064542, 2065726, 128⟩, ⟨2065726, 2066830, 127⟩, ⟨2066830, 2079166, 0⟩, ⟨2079166, 2091326, 128⟩, ⟨2091326, 2566830, 127⟩, ⟨2566830, 2579166, 0⟩, ⟨2579166, 2591326, 128⟩, ⟨2591326, 3031214, 127⟩, ⟨3031214, 3043550, 0⟩, ⟨3043550, 3047806, 128⟩, ⟨3047806, 3066830, 127⟩, ⟨3066830, 3079166, 0⟩, ⟨3079166, 3091326, 128⟩, ⟨3091326, 3566830, 127⟩, ⟨3566830, 3579166, 0⟩, ⟨3579166, 3591326, 128⟩, ⟨3591326, 4000000, 127⟩] }
]
def ports5 : List AutoTSN.Port := [
  -- SW-3A-p6
  { src := 20, dst := 21, base := 0, entries := [⟨0, 6816, 127⟩, ⟨6816, 19152, 0⟩, ⟨19152, 21360, 128⟩, ⟨21360, 24152, 0⟩, ⟨24152, 26360, 128⟩, ⟨26360, 34272, 127⟩, ⟨34272, 46608, 0⟩, ⟨46608, 47792, 128⟩, ⟨47792, 1006816, 127⟩, ⟨1006816, 1019152, 0⟩, ⟨1019152, 1021360, 128⟩, ⟨1021360, 1024152, 0⟩, ⟨1024152, 1026360, 128⟩, ⟨1026360, 1034272, 127⟩, ⟨1034272, 1046608, 0⟩, ⟨1046608, 1047792, 128⟩, ⟨1047792, 2006816, 127⟩, ⟨2006816, 2019152, 0⟩, ⟨2019152, 2021360, 128⟩, ⟨2021360, 2024152, 0⟩, ⟨2024152, 2026360, 128⟩, ⟨2026360, 2034272, 127⟩, ⟨2034272, 2046608, 0⟩, ⟨2046608, 2047792, 128⟩, ⟨2047792, 3006816, 127⟩, ⟨3006816, 3019152, 0⟩, ⟨3019152, 3021360, 128⟩, ⟨3021360, 3024152, 0⟩, ⟨3024152, 3026360, 128⟩, ⟨3026360, 3030496, 0⟩, ⟨3030496, 3031680, 128⟩, ⟨3031680, 3039448, 0⟩, ⟨3039448, 3040632, 128⟩, ⟨3040632, 3046608, 0⟩, ⟨3046608, 3047792, 128⟩, ⟨3047792, 4000000, 127⟩] },
  -- SW-3A-p5
  { src := 20, dst := 25, base := 0, entries := [⟨0, 61224, 127⟩, ⟨61224, 73560, 0⟩, ⟨73560, 85720, 128⟩, ⟨85720, 1061224, 127⟩, ⟨1061224, 1073560, 0⟩, ⟨1073560, 1085720, 128⟩, ⟨1085720, 2061224, 127⟩, ⟨2061224, 2073560, 0⟩, ⟨2073560, 2085720, 128⟩, ⟨2085720, 3061224, 127⟩, ⟨3061224, 3073560, 0⟩, ⟨3073560, 3085720, 128⟩, ⟨3085720, 4000000, 127⟩] },
  -- SW-3B-p6
  { src := 21, dst := 28, base := 0, entries := [⟨0, 24390, 0⟩, ⟨24390, 46470, 128⟩, ⟨46470, 50822, 0⟩, ⟨50822, 62662, 128⟩, ⟨62662, 901030, 127⟩, ⟨901030, 1024390, 0⟩, ⟨1024390, 1046470, 128⟩, ⟨1046470, 1050822, 0⟩, ⟨1050822, 1062662, 128⟩, ⟨1062662, 1901030, 127⟩, ⟨1901030, 2024390, 0⟩, ⟨2024390, 2046470, 128⟩, ⟨2046470, 2050822, 0⟩, ⟨2050822, 2062662, 128⟩, ⟨2062662, 2901030, 127⟩, ⟨2901030, 3024390, 0⟩, ⟨3024390, 3046470, 128⟩, ⟨3046470, 3050822, 0⟩, ⟨3050822, 3062662, 128⟩, ⟨3062662, 3901030, 127⟩, ⟨3901030, 4000000, 0⟩] },
  -- SW-3B-p7
  { src := 21, dst := 26, base := 0, entries := [⟨0, 2920302, 127⟩, ⟨2920302, 3043662, 0⟩, ⟨3043662, 3055502, 128⟩, ⟨3055502, 4000000, 127⟩] },
  -- SW-3B-p2
  { src := 21, dst := 27, base := 0, entries := [⟨0, 2911350, 127⟩, ⟨2911350, 3034710, 0⟩, ⟨3034710, 3046550, 128⟩, ⟨3046550, 4000000, 127⟩] },
  -- SW-3B-p3
  { src := 21, dst := 12, base := 0, entries := [⟨0, 13784, 127⟩, ⟨13784, 26120, 0⟩, ⟨26120, 28328, 128⟩, ⟨28328, 31120, 0⟩, ⟨31120, 33328, 128⟩, ⟨33328, 42992, 127⟩, ⟨42992, 55328, 0⟩, ⟨55328, 56512, 128⟩, ⟨56512, 1013784, 127⟩, ⟨1013784, 1026120, 0⟩, ⟨1026120, 1028328, 128⟩, ⟨1028328, 1031120, 0⟩, ⟨1031120, 1033328, 128⟩, ⟨1033328, 1040944, 127⟩, ⟨1040944, 1053280, 0⟩, ⟨1053280, 1055488, 128⟩, ⟨1055488, 2013784, 127⟩, ⟨2013784, 2026120, 0⟩, ⟨2026120, 2028328, 128⟩, ⟨2028328, 2031120, 0⟩, ⟨2031120, 2033328, 128⟩, ⟨2033328, 2042992, 127⟩, ⟨2042992, 2055328, 0⟩, ⟨2055328, 2056512, 128⟩, ⟨2056512, 3013784, 127⟩, ⟨3013784, 3026120, 0⟩, ⟨3026120, 3028328, 128⟩, ⟨3028328, 3031120, 0⟩, ⟨3031120, 3033328, 128⟩, ⟨3033328, 4000000, 127⟩] },
  -- SW-3B-p4
  { src := 21, dst := 20, base := 0, entries := [⟨0, 51640, 127⟩, ⟨51640, 63976, 0⟩, ⟨63976, 76136, 128⟩, ⟨76136, 551640, 127⟩, ⟨551640, 563976, 0⟩, ⟨563976, 576136, 128⟩, ⟨576136, 1051640, 127⟩, ⟨1051640, 1063976, 0⟩, ⟨1063976, 1076136, 128⟩, ⟨1076136, 1551640, 127⟩, ⟨1551640, 1563976, 0⟩, ⟨1563976, 1576136, 128⟩, ⟨1576136, 2051640, 127⟩, ⟨2051640, 2063976, 0⟩, ⟨2063976, 2076136, 128⟩, ⟨2076136, 2551640, 127⟩, ⟨2551640, 2563976, 0⟩, ⟨2563976, 2576136, 128⟩, ⟨2576136, 3051640, 127⟩, ⟨3051640, 3063976, 0⟩, ⟨3063976, 3076136, 128⟩, ⟨3076136, 3551640, 127⟩, ⟨3551640, 3563976, 0⟩, ⟨3563976, 3576136, 128⟩, ⟨3576136, 4000000, 127⟩] },
  -- SW-3B-p10
  { src := 21, dst := 29, base := 0, entries := [⟨0, 29390, 0⟩, ⟨29390, 51470, 128⟩, ⟨51470, 906030, 127⟩, ⟨906030, 1029390, 0⟩, ⟨1029390, 1051470, 128⟩, ⟨1051470, 1906030, 127⟩, ⟨1906030, 2029390, 0⟩, ⟨2029390, 2051470, 128⟩, ⟨2051470, 2906030, 127⟩, ⟨2906030, 3029390, 0⟩, ⟨3029390, 3051470, 128⟩, ⟨3051470, 3906030, 127⟩, ⟨3906030, 4000000, 0⟩] },
  -- TCMS-1-p1
  { src := 2, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 7624, 128⟩, ⟨7624, 8208, 0⟩, ⟨8208, 13808, 128⟩, ⟨13808, 15416, 0⟩, ⟨15416, 25784, 128⟩, ⟨25784, 26576, 0⟩, ⟨26576, 41104, 128⟩, ⟨41104, 43920, 0⟩, ⟨43920, 53264, 128⟩, ⟨53264, 987480, 127⟩, ⟨987480, 999816, 0⟩, ⟨999816, 1007624, 128⟩, ⟨1007624, 1008208, 0⟩, ⟨1008208, 1012624, 128⟩, ⟨1012624, 1015416, 0⟩, ⟨1015416, 1018808, 128⟩, ⟨1018808, 1026576, 0⟩, ⟨1026576, 1039920, 128⟩, ⟨1039920, 1988664, 127⟩, ⟨1988664, 2001000, 0⟩, ⟨2001000, 2007624, 128⟩, ⟨2007624, 2008208, 0⟩, ⟨2008208, 2012624, 128⟩, ⟨2012624, 2015416, 0⟩, ⟨2015416, 2017624, 128⟩, ⟨2017624, 2027760, 0⟩, ⟨2027760, 2039920, 128⟩, ⟨2039920, 2988664, 127⟩, ⟨2988664, 3001000, 0⟩, ⟨3001000, 3007624, 128⟩, ⟨3007624, 3008208, 0⟩, ⟨3008208, 3012624, 128⟩, ⟨3012624, 3015416, 0⟩, ⟨3015416, 3018808, 128⟩, ⟨3018808, 3026576, 0⟩, ⟨3026576, 3039920, 128⟩, ⟨3039920, 3988664, 127⟩, ⟨3988664, 4000000, 0⟩] }
]
def ports6 : List AutoTSN.Port := [
  -- TCMS-3-p3
  { src := 25, dst := 20, base := 0, entries := [⟨0, 23918, 127⟩, ⟨23918, 36254, 0⟩, ⟨36254, 48670, 128⟩, ⟨48670, 1023918, 127⟩, ⟨1023918, 1036254, 0⟩, ⟨1036254, 1040510, 128⟩, ⟨1040510, 2023918, 127⟩, ⟨2023918, 2036254, 0⟩, ⟨2036254, 2040510, 128⟩, ⟨2040510, 3023918, 127⟩, ⟨3023918, 3036254, 0⟩, ⟨3036254, 3040510, 128⟩, ⟨3040510, 4000000, 127⟩] },
  -- TRU-1-p0
  { src := 7, dst := 1, base := 0, entries := [⟨0, 21696, 0⟩, ⟨21696, 43776, 128⟩, ⟨43776, 898336, 127⟩, ⟨898336, 1021696, 0⟩, ⟨1021696, 1043776, 128⟩, ⟨1043776, 1898336, 127⟩, ⟨1898336, 2021696, 0⟩, ⟨2021696, 2043776, 128⟩, ⟨2043776, 2898336, 127⟩, ⟨2898336, 3021696, 0⟩, ⟨3021696, 3043776, 128⟩, ⟨3043776, 3898336, 127⟩, ⟨3898336, 4000000, 0⟩] },
  -- TRU-3-p0
  { src := 29, dst := 21, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 28080, 128⟩, ⟨28080, 882640, 127⟩, ⟨882640, 1006000, 0⟩, ⟨1006000, 1028080, 128⟩, ⟨1028080, 1882640, 127⟩, ⟨1882640, 2006000, 0⟩, ⟨2006000, 2028080, 128⟩, ⟨2028080, 2882640, 127⟩, ⟨2882640, 3006000, 0⟩, ⟨3006000, 3028080, 128⟩, ⟨3028080, 3882640, 127⟩, ⟨3882640, 4000000, 0⟩] }
]
def ports : List AutoTSN.Port := ports0 ++ ports1 ++ ports2 ++ ports3 ++ ports4 ++ ports5 ++ ports6

def net : AutoTSN.Net := { cycle := 4000000, overhead := 20, isolation := true, devices, links, streams, windows, tas := 128, ports }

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
