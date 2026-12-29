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
Network: Zonal vehicle architecture
SHA-256 of the certificate inputs: 41cf928ac4c01730557c24acd2374878147f54984233cd68a68763f46b44ac5e
Devices: 30, cables: 33, streams: 50, windows: 434. -/

def devices : List AutoTSN.Device := [
  ⟨1000, 1000⟩, -- SW-C
  ⟨1000, 1000⟩, -- ADAS
  ⟨1000, 1000⟩, -- VC
  ⟨1000, 1000⟩, -- TCU
  ⟨1000, 1000⟩, -- IVI
  ⟨1000, 1000⟩, -- CKP
  ⟨1000, 1000⟩, -- ZC-FL
  ⟨1000, 1000⟩, -- ZC-FR
  ⟨1000, 1000⟩, -- ZC-RL
  ⟨1000, 1000⟩, -- ZC-RR
  ⟨1000, 1000⟩, -- CAM-FW
  ⟨1000, 1000⟩, -- RAD-FL
  ⟨1000, 1000⟩, -- LID-F
  ⟨1000, 1000⟩, -- EPS
  ⟨1000, 1000⟩, -- HL-L
  ⟨1000, 1000⟩, -- CAM-FT
  ⟨1000, 1000⟩, -- RAD-FR
  ⟨1000, 1000⟩, -- RAD-F
  ⟨1000, 1000⟩, -- IBC
  ⟨1000, 1000⟩, -- HL-R
  ⟨1000, 1000⟩, -- CAM-SL
  ⟨1000, 1000⟩, -- RAD-RL
  ⟨1000, 1000⟩, -- OBC
  ⟨1000, 1000⟩, -- BMS
  ⟨1000, 1000⟩, -- DOOR-L
  ⟨1000, 1000⟩, -- CAM-RV
  ⟨1000, 1000⟩, -- RAD-RR
  ⟨1000, 1000⟩, -- EDU
  ⟨1000, 1000⟩, -- TL
  ⟨1000, 1000⟩ -- DOOR-R
]

def links : List AutoTSN.Link := [
  ⟨6, 0, 10000, 13⟩,
  ⟨7, 0, 10000, 13⟩,
  ⟨8, 0, 2500, 13⟩,
  ⟨9, 0, 2500, 13⟩,
  ⟨6, 7, 2500, 8⟩,
  ⟨7, 9, 2500, 18⟩,
  ⟨9, 8, 2500, 8⟩,
  ⟨8, 6, 2500, 18⟩,
  ⟨1, 0, 10000, 3⟩,
  ⟨2, 0, 10000, 3⟩,
  ⟨3, 0, 1000, 5⟩,
  ⟨4, 0, 1000, 5⟩,
  ⟨5, 0, 1000, 5⟩,
  ⟨10, 6, 1000, 10⟩,
  ⟨11, 6, 1000, 10⟩,
  ⟨12, 6, 1000, 10⟩,
  ⟨13, 6, 100, 8⟩,
  ⟨14, 6, 100, 8⟩,
  ⟨15, 7, 1000, 10⟩,
  ⟨16, 7, 1000, 10⟩,
  ⟨17, 7, 1000, 10⟩,
  ⟨18, 7, 100, 8⟩,
  ⟨19, 7, 100, 8⟩,
  ⟨20, 8, 1000, 10⟩,
  ⟨21, 8, 1000, 10⟩,
  ⟨22, 8, 100, 8⟩,
  ⟨23, 8, 100, 8⟩,
  ⟨24, 8, 100, 8⟩,
  ⟨25, 9, 1000, 10⟩,
  ⟨26, 9, 1000, 10⟩,
  ⟨27, 9, 100, 8⟩,
  ⟨28, 9, 100, 8⟩,
  ⟨29, 9, 100, 8⟩
]

def streams : List AutoTSN.Stream := [
  -- S1
  { size := 1500, period := 125000, latency := 100000, jitter := 5000, within := true, route := [10, 6, 0, 1] },
  -- S2
  { size := 1500, period := 125000, latency := 100000, jitter := 5000, within := true, route := [15, 7, 0, 1] },
  -- S3
  { size := 1500, period := 125000, latency := 100000, jitter := 5000, within := true, route := [12, 6, 0, 1] },
  -- S4
  { size := 1500, period := 250000, latency := 200000, jitter := 10000, within := true, route := [25, 9, 0, 1] },
  -- S5
  { size := 1500, period := 250000, latency := 200000, jitter := 10000, within := true, route := [20, 8, 0, 1] },
  -- S6
  { size := 1000, period := 500000, latency := 200000, jitter := 10000, within := true, route := [17, 7, 0, 1] },
  -- S7
  { size := 800, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [11, 6, 0, 1] },
  -- S8
  { size := 800, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [16, 7, 0, 1] },
  -- S9
  { size := 800, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [21, 8, 0, 1] },
  -- S10
  { size := 800, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [26, 9, 0, 1] },
  -- S11
  { size := 1500, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [10, 6, 0, 2] },
  -- S12
  { size := 1000, period := 1000000, latency := 300000, jitter := 20000, within := true, route := [17, 7, 0, 2] },
  -- S13
  { size := 1000, period := 1000000, latency := 150000, jitter := 10000, within := true, route := [1, 0, 2] },
  -- S14
  { size := 256, period := 1000000, latency := 150000, jitter := 10000, within := true, route := [2, 0, 1] },
  -- S15
  { size := 512, period := 500000, latency := 100000, jitter := 5000, within := true, route := [1, 0, 2] },
  -- S16
  { size := 512, period := 500000, latency := 100000, jitter := 5000, within := true, route := [2, 0, 1] },
  -- S17
  { size := 128, period := 1000000, latency := 100000, jitter := 2000, within := true, route := [2, 0, 6, 13] },
  -- S18
  { size := 128, period := 1000000, latency := 100000, jitter := 2000, within := true, route := [13, 6, 0, 2] },
  -- S19
  { size := 128, period := 1000000, latency := 100000, jitter := 2000, within := true, route := [2, 0, 7, 18] },
  -- S20
  { size := 128, period := 1000000, latency := 100000, jitter := 2000, within := true, route := [18, 7, 0, 2] },
  -- S21
  { size := 128, period := 500000, latency := 100000, jitter := 2000, within := true, route := [2, 0, 9, 27] },
  -- S22
  { size := 128, period := 500000, latency := 100000, jitter := 2000, within := true, route := [27, 9, 0, 2] },
  -- S23
  { size := 128, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [13, 6, 0, 1] },
  -- S24
  { size := 128, period := 1000000, latency := 200000, jitter := 10000, within := true, route := [18, 7, 0, 1] },
  -- S25
  { size := 64, period := 1000000, latency := 150000, jitter := 5000, within := true, route := [18, 7, 9, 27] },
  -- S26
  { size := 64, period := 1000000, latency := 150000, jitter := 5000, within := true, route := [13, 6, 7, 18] },
  -- S27
  { size := 256, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [23, 8, 0, 2] },
  -- S28
  { size := 128, period := 1000000, latency := 500000, jitter := 20000, within := true, route := [2, 0, 8, 23] },
  -- S29
  { size := 64, period := 2000000, latency := 500000, jitter := 50000, within := true, route := [23, 8, 22] },
  -- S30
  { size := 64, period := 2000000, latency := 500000, jitter := 50000, within := true, route := [23, 8, 9, 27] },
  -- S31
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [22, 8, 0, 2] },
  -- S32
  { size := 128, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [2, 0, 8, 22] },
  -- S33
  { size := 256, period := 2000000, latency := 1000000, jitter := 50000, within := true, route := [1, 0, 6, 14] },
  -- S34
  { size := 256, period := 2000000, latency := 1000000, jitter := 50000, within := true, route := [1, 0, 7, 19] },
  -- S35
  { size := 64, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [2, 0, 9, 28] },
  -- S36
  { size := 64, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [24, 8, 0, 2] },
  -- S37
  { size := 64, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [29, 9, 0, 2] },
  -- S38
  { size := 64, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [2, 0, 8, 24] },
  -- S39
  { size := 64, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [2, 0, 9, 29] },
  -- S40
  { size := 1500, period := 250000, latency := 250000, jitter := 20000, within := true, route := [25, 9, 0, 4] },
  -- S41
  { size := 1500, period := 1000000, latency := 1000000, jitter := 50000, within := true, route := [20, 8, 0, 4] },
  -- S42
  { size := 1000, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [1, 0, 5] },
  -- S43
  { size := 512, period := 2000000, latency := 1000000, jitter := 100000, within := true, route := [2, 0, 5] },
  -- S44
  { size := 1000, period := 2000000, latency := 2000000, jitter := 200000, within := true, route := [4, 0, 5] },
  -- S45
  { size := 128, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [5, 0, 2] },
  -- S46
  { size := 256, period := 2000000, latency := 500000, jitter := 50000, within := true, route := [5, 0, 1] },
  -- S47
  { size := 1000, period := 1000000, latency := 500000, jitter := 50000, within := true, route := [3, 0, 1] },
  -- S48
  { size := 512, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [3, 0, 2] },
  -- S49
  { size := 512, period := 2000000, latency := 2000000, jitter := 100000, within := true, route := [2, 0, 3] },
  -- S50
  { size := 1500, period := 1000000, latency := 1000000, jitter := 100000, within := true, route := [3, 0, 4] }
]

def windows0 : List AutoTSN.Window := [
  ⟨14, 1, 0, 1000, 1426⟩,
  ⟨41, 1, 0, 1426, 2242⟩,
  ⟨12, 1, 0, 5610, 6426⟩,
  ⟨32, 1, 0, 6426, 6647⟩,
  ⟨33, 1, 0, 6647, 6868⟩,
  ⟨14, 1, 0, 501000, 501426⟩,
  ⟨14, 1, 0, 1001000, 1001426⟩,
  ⟨12, 1, 0, 1005610, 1006426⟩,
  ⟨14, 1, 0, 1501000, 1501426⟩,
  ⟨29, 23, 8, 6444, 13164⟩,
  ⟨26, 23, 8, 15317, 37397⟩,
  ⟨28, 23, 8, 37397, 44117⟩,
  ⟨26, 23, 8, 1015317, 1037397⟩,
  ⟨1, 15, 7, 6000, 18160⟩,
  ⟨1, 15, 7, 131000, 143160⟩,
  ⟨1, 15, 7, 256000, 268160⟩,
  ⟨1, 15, 7, 381000, 393160⟩,
  ⟨1, 15, 7, 506000, 518160⟩,
  ⟨1, 15, 7, 631000, 643160⟩,
  ⟨1, 15, 7, 756000, 768160⟩,
  ⟨1, 15, 7, 881000, 893160⟩,
  ⟨1, 15, 7, 1006000, 1018160⟩,
  ⟨1, 15, 7, 1131000, 1143160⟩,
  ⟨1, 15, 7, 1256000, 1268160⟩,
  ⟨1, 15, 7, 1381000, 1393160⟩,
  ⟨1, 15, 7, 1506000, 1518160⟩,
  ⟨1, 15, 7, 1631000, 1643160⟩,
  ⟨1, 15, 7, 1756000, 1768160⟩,
  ⟨1, 15, 7, 1881000, 1893160⟩,
  ⟨0, 10, 6, 1000, 13160⟩,
  ⟨10, 10, 6, 113840, 126000⟩,
  ⟨0, 10, 6, 126000, 138160⟩,
  ⟨0, 10, 6, 251000, 263160⟩,
  ⟨0, 10, 6, 376000, 388160⟩,
  ⟨0, 10, 6, 501000, 513160⟩,
  ⟨0, 10, 6, 626000, 638160⟩,
  ⟨0, 10, 6, 751000, 763160⟩,
  ⟨0, 10, 6, 876000, 888160⟩,
  ⟨0, 10, 6, 1001000, 1013160⟩,
  ⟨10, 10, 6, 1113840, 1126000⟩,
  ⟨0, 10, 6, 1126000, 1138160⟩,
  ⟨0, 10, 6, 1251000, 1263160⟩,
  ⟨0, 10, 6, 1376000, 1388160⟩,
  ⟨0, 10, 6, 1501000, 1513160⟩,
  ⟨0, 10, 6, 1626000, 1638160⟩,
  ⟨0, 10, 6, 1751000, 1763160⟩,
  ⟨0, 10, 6, 1876000, 1888160⟩,
  ⟨3, 25, 9, 12352, 24512⟩,
  ⟨39, 25, 9, 24512, 36672⟩,
  ⟨3, 25, 9, 262352, 274512⟩,
  ⟨39, 25, 9, 274512, 286672⟩,
  ⟨3, 25, 9, 512352, 524512⟩,
  ⟨39, 25, 9, 524512, 536672⟩,
  ⟨3, 25, 9, 762352, 774512⟩,
  ⟨39, 25, 9, 774512, 786672⟩,
  ⟨3, 25, 9, 1012352, 1024512⟩,
  ⟨39, 25, 9, 1024512, 1036672⟩,
  ⟨3, 25, 9, 1262352, 1274512⟩,
  ⟨39, 25, 9, 1274512, 1286672⟩,
  ⟨3, 25, 9, 1512352, 1524512⟩,
  ⟨39, 25, 9, 1524512, 1536672⟩,
  ⟨3, 25, 9, 1762352, 1774512⟩,
  ⟨39, 25, 9, 1774512, 1786672⟩,
  ⟨40, 20, 8, 5192, 17352⟩,
  ⟨4, 20, 8, 17352, 29512⟩,
  ⟨4, 20, 8, 267352, 279512⟩,
  ⟨4, 20, 8, 517352, 529512⟩,
  ⟨4, 20, 8, 767352, 779512⟩,
  ⟨40, 20, 8, 1005192, 1017352⟩,
  ⟨4, 20, 8, 1017352, 1029512⟩,
  ⟨4, 20, 8, 1267352, 1279512⟩,
  ⟨4, 20, 8, 1517352, 1529512⟩,
  ⟨4, 20, 8, 1767352, 1779512⟩,
  ⟨44, 5, 0, 53050, 54234⟩,
  ⟨45, 5, 0, 76626, 78834⟩,
  ⟨44, 5, 0, 1053050, 1054234⟩,
  ⟨35, 24, 8, 56679, 63399⟩,
  ⟨36, 29, 9, 61679, 68399⟩,
  ⟨21, 27, 9, 1000, 12840⟩,
  ⟨21, 27, 9, 501000, 512840⟩,
  ⟨21, 27, 9, 1001000, 1012840⟩,
  ⟨21, 27, 9, 1501000, 1512840⟩,
  ⟨25, 13, 6, 6327, 13047⟩,
  ⟨17, 13, 6, 16322, 28162⟩,
  ⟨22, 13, 6, 28162, 40002⟩,
  ⟨25, 13, 6, 1006327, 1013047⟩,
  ⟨17, 13, 6, 1016322, 1028162⟩,
  ⟨22, 13, 6, 1028162, 1040002⟩,
  ⟨19, 18, 7, 11322, 23162⟩,
  ⟨24, 18, 7, 23162, 29882⟩,
  ⟨23, 18, 7, 33162, 45002⟩,
  ⟨19, 18, 7, 1011322, 1023162⟩,
  ⟨24, 18, 7, 1023162, 1029882⟩,
  ⟨23, 18, 7, 1033162, 1045002⟩,
  ⟨43, 4, 0, 7240, 15400⟩,
  ⟨2, 12, 6, 11000, 23160⟩,
  ⟨2, 12, 6, 136000, 148160⟩,
  ⟨2, 12, 6, 261000, 273160⟩,
  ⟨2, 12, 6, 386000, 398160⟩,
  ⟨2, 12, 6, 511000, 523160⟩,
  ⟨2, 12, 6, 636000, 648160⟩,
  ⟨2, 12, 6, 761000, 773160⟩,
  ⟨2, 12, 6, 886000, 898160⟩,
  ⟨2, 12, 6, 1011000, 1023160⟩,
  ⟨2, 12, 6, 1136000, 1148160⟩,
  ⟨2, 12, 6, 1261000, 1273160⟩,
  ⟨2, 12, 6, 1386000, 1398160⟩,
  ⟨2, 12, 6, 1511000, 1523160⟩,
  ⟨2, 12, 6, 1636000, 1648160⟩,
  ⟨2, 12, 6, 1761000, 1773160⟩,
  ⟨2, 12, 6, 1886000, 1898160⟩,
  ⟨30, 22, 8, 46354, 58194⟩,
  ⟨5, 17, 7, 41840, 50000⟩,
  ⟨5, 17, 7, 541840, 550000⟩,
  ⟨11, 17, 7, 550000, 558160⟩,
  ⟨5, 17, 7, 1041840, 1050000⟩,
  ⟨5, 17, 7, 1541840, 1550000⟩,
  ⟨11, 17, 7, 1550000, 1558160⟩,
  ⟨6, 11, 6, 1547, 8107⟩,
  ⟨6, 11, 6, 1001547, 1008107⟩,
  ⟨7, 16, 7, 58600, 65160⟩,
  ⟨7, 16, 7, 1058600, 1065160⟩,
  ⟨8, 21, 8, 46632, 53192⟩,
  ⟨8, 21, 8, 1046632, 1053192⟩,
  ⟨9, 26, 9, 51632, 58192⟩,
  ⟨9, 26, 9, 1051632, 1058192⟩,
  ⟨15, 0, 1, 4786, 5212⟩,
  ⟨13, 0, 1, 9786, 10007⟩,
  ⟨6, 0, 1, 14786, 15442⟩,
  ⟨0, 0, 1, 20399, 21615⟩,
  ⟨1, 0, 1, 25399, 26615⟩,
  ⟨2, 0, 1, 30399, 31615⟩,
  ⟨3, 0, 1, 35399, 36615⟩,
  ⟨4, 0, 1, 40399, 41615⟩,
  ⟨22, 0, 1, 46142, 46261⟩,
  ⟨23, 0, 1, 51142, 51261⟩,
  ⟨5, 0, 1, 56839, 57655⟩,
  ⟨8, 0, 1, 61839, 62495⟩,
  ⟨9, 0, 1, 66839, 67495⟩,
  ⟨7, 0, 1, 71839, 72495⟩,
  ⟨46, 0, 1, 76839, 77655⟩,
  ⟨45, 0, 1, 81839, 82060⟩,
  ⟨0, 0, 1, 145399, 146615⟩,
  ⟨1, 0, 1, 150399, 151615⟩,
  ⟨2, 0, 1, 155399, 156615⟩,
  ⟨0, 0, 1, 270399, 271615⟩,
  ⟨1, 0, 1, 275399, 276615⟩,
  ⟨2, 0, 1, 280399, 281615⟩,
  ⟨3, 0, 1, 285399, 286615⟩,
  ⟨4, 0, 1, 290399, 291615⟩,
  ⟨0, 0, 1, 395399, 396615⟩,
  ⟨1, 0, 1, 400399, 401615⟩,
  ⟨2, 0, 1, 405399, 406615⟩,
  ⟨15, 0, 1, 504786, 505212⟩,
  ⟨0, 0, 1, 520399, 521615⟩,
  ⟨1, 0, 1, 525399, 526615⟩,
  ⟨2, 0, 1, 530399, 531615⟩,
  ⟨3, 0, 1, 535399, 536615⟩,
  ⟨4, 0, 1, 540399, 541615⟩,
  ⟨5, 0, 1, 556839, 557655⟩,
  ⟨0, 0, 1, 645399, 646615⟩,
  ⟨1, 0, 1, 650399, 651615⟩,
  ⟨2, 0, 1, 655399, 656615⟩,
  ⟨0, 0, 1, 770399, 771615⟩,
  ⟨1, 0, 1, 775399, 776615⟩,
  ⟨2, 0, 1, 780399, 781615⟩,
  ⟨3, 0, 1, 785399, 786615⟩,
  ⟨4, 0, 1, 790399, 791615⟩,
  ⟨0, 0, 1, 895399, 896615⟩,
  ⟨1, 0, 1, 900399, 901615⟩,
  ⟨2, 0, 1, 905399, 906615⟩,
  ⟨15, 0, 1, 1004786, 1005212⟩,
  ⟨13, 0, 1, 1009786, 1010007⟩,
  ⟨6, 0, 1, 1014786, 1015442⟩,
  ⟨0, 0, 1, 1020399, 1021615⟩,
  ⟨1, 0, 1, 1025399, 1026615⟩,
  ⟨2, 0, 1, 1030399, 1031615⟩,
  ⟨3, 0, 1, 1035399, 1036615⟩,
  ⟨4, 0, 1, 1040399, 1041615⟩,
  ⟨22, 0, 1, 1046142, 1046261⟩,
  ⟨23, 0, 1, 1051142, 1051261⟩,
  ⟨5, 0, 1, 1056839, 1057655⟩,
  ⟨8, 0, 1, 1061839, 1062495⟩,
  ⟨9, 0, 1, 1066839, 1067495⟩,
  ⟨7, 0, 1, 1071839, 1072495⟩,
  ⟨46, 0, 1, 1076839, 1077655⟩,
  ⟨0, 0, 1, 1145399, 1146615⟩,
  ⟨1, 0, 1, 1150399, 1151615⟩,
  ⟨2, 0, 1, 1155399, 1156615⟩,
  ⟨0, 0, 1, 1270399, 1271615⟩,
  ⟨1, 0, 1, 1275399, 1276615⟩,
  ⟨2, 0, 1, 1280399, 1281615⟩,
  ⟨3, 0, 1, 1285399, 1286615⟩,
  ⟨4, 0, 1, 1290399, 1291615⟩,
  ⟨0, 0, 1, 1395399, 1396615⟩,
  ⟨1, 0, 1, 1400399, 1401615⟩,
  ⟨2, 0, 1, 1405399, 1406615⟩,
  ⟨15, 0, 1, 1504786, 1505212⟩,
  ⟨0, 0, 1, 1520399, 1521615⟩,
  ⟨1, 0, 1, 1525399, 1526615⟩
]
def windows1 : List AutoTSN.Window := [
  ⟨2, 0, 1, 1530399, 1531615⟩,
  ⟨3, 0, 1, 1535399, 1536615⟩,
  ⟨4, 0, 1, 1540399, 1541615⟩,
  ⟨5, 0, 1, 1556839, 1557655⟩,
  ⟨0, 0, 1, 1645399, 1646615⟩,
  ⟨1, 0, 1, 1650399, 1651615⟩,
  ⟨2, 0, 1, 1655399, 1656615⟩,
  ⟨0, 0, 1, 1770399, 1771615⟩,
  ⟨1, 0, 1, 1775399, 1776615⟩,
  ⟨2, 0, 1, 1780399, 1781615⟩,
  ⟨3, 0, 1, 1785399, 1786615⟩,
  ⟨4, 0, 1, 1790399, 1791615⟩,
  ⟨0, 0, 1, 1895399, 1896615⟩,
  ⟨1, 0, 1, 1900399, 1901615⟩,
  ⟨2, 0, 1, 1905399, 1906615⟩,
  ⟨41, 0, 5, 5245, 13405⟩,
  ⟨42, 0, 5, 13405, 17661⟩,
  ⟨43, 0, 5, 18405, 26565⟩,
  ⟨40, 0, 4, 28239, 40399⟩,
  ⟨39, 0, 4, 47559, 59719⟩,
  ⟨49, 0, 4, 59719, 71879⟩,
  ⟨39, 0, 4, 297559, 309719⟩,
  ⟨39, 0, 4, 547559, 559719⟩,
  ⟨39, 0, 4, 797559, 809719⟩,
  ⟨40, 0, 4, 1028239, 1040399⟩,
  ⟨39, 0, 4, 1047559, 1059719⟩,
  ⟨49, 0, 4, 1059719, 1071879⟩,
  ⟨39, 0, 4, 1297559, 1309719⟩,
  ⟨39, 0, 4, 1547559, 1559719⟩,
  ⟨39, 0, 4, 1797559, 1809719⟩,
  ⟨48, 0, 3, 5331, 9587⟩,
  ⟨14, 0, 2, 4429, 4855⟩,
  ⟨12, 0, 2, 9429, 10245⟩,
  ⟨21, 0, 2, 19335, 19454⟩,
  ⟨19, 0, 2, 29302, 29421⟩,
  ⟨17, 0, 2, 34302, 34421⟩,
  ⟨26, 0, 2, 44302, 44523⟩,
  ⟨44, 0, 2, 57239, 57358⟩,
  ⟨30, 0, 2, 64689, 64808⟩,
  ⟨35, 0, 2, 69689, 69757⟩,
  ⟨36, 0, 2, 74689, 74757⟩,
  ⟨47, 0, 2, 81095, 81521⟩,
  ⟨10, 0, 2, 133239, 134455⟩,
  ⟨14, 0, 2, 504429, 504855⟩,
  ⟨21, 0, 2, 519335, 519454⟩,
  ⟨11, 0, 2, 564999, 565815⟩,
  ⟨14, 0, 2, 1004429, 1004855⟩,
  ⟨12, 0, 2, 1009429, 1010245⟩,
  ⟨21, 0, 2, 1019335, 1019454⟩,
  ⟨19, 0, 2, 1029302, 1029421⟩,
  ⟨17, 0, 2, 1034302, 1034421⟩,
  ⟨26, 0, 2, 1044302, 1044523⟩,
  ⟨44, 0, 2, 1057239, 1057358⟩,
  ⟨10, 0, 2, 1133239, 1134455⟩,
  ⟨14, 0, 2, 1504429, 1504855⟩,
  ⟨21, 0, 2, 1519335, 1519454⟩,
  ⟨11, 0, 2, 1564999, 1565815⟩,
  ⟨16, 0, 6, 4241, 4360⟩,
  ⟨32, 0, 6, 9650, 9871⟩,
  ⟨16, 0, 6, 1004241, 1004360⟩,
  ⟨18, 0, 7, 4360, 4479⟩,
  ⟨33, 0, 7, 9871, 10092⟩,
  ⟨18, 0, 7, 1004360, 1004479⟩,
  ⟨27, 0, 8, 4905, 5379⟩,
  ⟨31, 0, 8, 9905, 10379⟩,
  ⟨27, 0, 8, 1004905, 1005379⟩,
  ⟨37, 0, 8, 1009922, 1010191⟩,
  ⟨20, 0, 9, 4122, 4596⟩,
  ⟨34, 0, 9, 9565, 9834⟩,
  ⟨20, 0, 9, 504122, 504596⟩,
  ⟨20, 0, 9, 1004122, 1004596⟩,
  ⟨38, 0, 9, 1009854, 1010123⟩,
  ⟨20, 0, 9, 1504122, 1504596⟩,
  ⟨49, 3, 0, 44554, 56714⟩,
  ⟨46, 3, 0, 65674, 73834⟩,
  ⟨47, 3, 0, 73834, 78090⟩,
  ⟨49, 3, 0, 1044554, 1056714⟩,
  ⟨46, 3, 0, 1065674, 1073834⟩,
  ⟨20, 2, 0, 1000, 1119⟩,
  ⟨16, 2, 0, 1119, 1238⟩,
  ⟨18, 2, 0, 1238, 1357⟩,
  ⟨15, 2, 0, 1357, 1783⟩,
  ⟨27, 2, 0, 1783, 1902⟩,
  ⟨48, 2, 0, 1902, 2328⟩,
  ⟨34, 2, 0, 6494, 6562⟩,
  ⟨13, 2, 0, 6562, 6783⟩,
  ⟨31, 2, 0, 6783, 6902⟩,
  ⟨42, 2, 0, 9976, 10402⟩,
  ⟨20, 2, 0, 501000, 501119⟩,
  ⟨15, 2, 0, 501357, 501783⟩,
  ⟨20, 2, 0, 1001000, 1001119⟩,
  ⟨16, 2, 0, 1001119, 1001238⟩,
  ⟨18, 2, 0, 1001238, 1001357⟩,
  ⟨15, 2, 0, 1001357, 1001783⟩,
  ⟨27, 2, 0, 1001783, 1001902⟩,
  ⟨13, 2, 0, 1006562, 1006783⟩,
  ⟨38, 2, 0, 1006783, 1006851⟩,
  ⟨37, 2, 0, 1006851, 1006919⟩,
  ⟨20, 2, 0, 1501000, 1501119⟩,
  ⟨15, 2, 0, 1501357, 1501783⟩,
  ⟨16, 6, 13, 7373, 19213⟩,
  ⟨16, 6, 13, 1007373, 1019213⟩,
  ⟨32, 6, 14, 12884, 34964⟩,
  ⟨6, 6, 0, 11117, 11773⟩,
  ⟨0, 6, 0, 16170, 17386⟩,
  ⟨2, 6, 0, 26170, 27386⟩,
  ⟨17, 6, 0, 31170, 31289⟩,
  ⟨22, 6, 0, 43010, 43129⟩,
  ⟨10, 6, 0, 129010, 130226⟩,
  ⟨0, 6, 0, 141170, 142386⟩,
  ⟨2, 6, 0, 151170, 152386⟩,
  ⟨0, 6, 0, 266170, 267386⟩,
  ⟨2, 6, 0, 276170, 277386⟩,
  ⟨0, 6, 0, 391170, 392386⟩,
  ⟨2, 6, 0, 401170, 402386⟩,
  ⟨0, 6, 0, 516170, 517386⟩,
  ⟨2, 6, 0, 526170, 527386⟩,
  ⟨0, 6, 0, 641170, 642386⟩,
  ⟨2, 6, 0, 651170, 652386⟩,
  ⟨0, 6, 0, 766170, 767386⟩,
  ⟨2, 6, 0, 776170, 777386⟩,
  ⟨0, 6, 0, 891170, 892386⟩,
  ⟨2, 6, 0, 901170, 902386⟩,
  ⟨6, 6, 0, 1011117, 1011773⟩,
  ⟨0, 6, 0, 1016170, 1017386⟩,
  ⟨2, 6, 0, 1026170, 1027386⟩,
  ⟨17, 6, 0, 1031170, 1031289⟩,
  ⟨22, 6, 0, 1043010, 1043129⟩,
  ⟨10, 6, 0, 1129010, 1130226⟩,
  ⟨0, 6, 0, 1141170, 1142386⟩,
  ⟨2, 6, 0, 1151170, 1152386⟩,
  ⟨0, 6, 0, 1266170, 1267386⟩,
  ⟨2, 6, 0, 1276170, 1277386⟩,
  ⟨0, 6, 0, 1391170, 1392386⟩,
  ⟨2, 6, 0, 1401170, 1402386⟩,
  ⟨0, 6, 0, 1516170, 1517386⟩,
  ⟨2, 6, 0, 1526170, 1527386⟩,
  ⟨0, 6, 0, 1641170, 1642386⟩,
  ⟨2, 6, 0, 1651170, 1652386⟩,
  ⟨0, 6, 0, 1766170, 1767386⟩,
  ⟨2, 6, 0, 1776170, 1777386⟩,
  ⟨0, 6, 0, 1891170, 1892386⟩,
  ⟨2, 6, 0, 1901170, 1902386⟩,
  ⟨25, 6, 7, 16055, 16324⟩,
  ⟨25, 6, 7, 1016055, 1016324⟩,
  ⟨33, 7, 19, 13105, 35185⟩,
  ⟨18, 7, 18, 7492, 19332⟩,
  ⟨25, 7, 18, 19332, 26052⟩,
  ⟨18, 7, 18, 1007492, 1019332⟩,
  ⟨25, 7, 18, 1019332, 1026052⟩,
  ⟨1, 7, 0, 21170, 22386⟩,
  ⟨19, 7, 0, 26170, 26289⟩,
  ⟨23, 7, 0, 48010, 48129⟩,
  ⟨5, 7, 0, 53010, 53826⟩,
  ⟨7, 7, 0, 68170, 68826⟩,
  ⟨1, 7, 0, 146170, 147386⟩,
  ⟨1, 7, 0, 271170, 272386⟩,
  ⟨1, 7, 0, 396170, 397386⟩,
  ⟨1, 7, 0, 521170, 522386⟩,
  ⟨5, 7, 0, 553010, 553826⟩,
  ⟨11, 7, 0, 561170, 561986⟩,
  ⟨1, 7, 0, 646170, 647386⟩,
  ⟨1, 7, 0, 771170, 772386⟩,
  ⟨1, 7, 0, 896170, 897386⟩,
  ⟨1, 7, 0, 1021170, 1022386⟩,
  ⟨19, 7, 0, 1026170, 1026289⟩,
  ⟨23, 7, 0, 1048010, 1048129⟩,
  ⟨5, 7, 0, 1053010, 1053826⟩,
  ⟨7, 7, 0, 1068170, 1068826⟩,
  ⟨1, 7, 0, 1146170, 1147386⟩,
  ⟨1, 7, 0, 1271170, 1272386⟩,
  ⟨1, 7, 0, 1396170, 1397386⟩,
  ⟨1, 7, 0, 1521170, 1522386⟩,
  ⟨5, 7, 0, 1553010, 1553826⟩,
  ⟨11, 7, 0, 1561170, 1561986⟩,
  ⟨1, 7, 0, 1646170, 1647386⟩,
  ⟨1, 7, 0, 1771170, 1772386⟩,
  ⟨1, 7, 0, 1896170, 1897386⟩,
  ⟨24, 7, 9, 32890, 33159⟩,
  ⟨24, 7, 9, 1032890, 1033159⟩,
  ⟨27, 8, 23, 8392, 20232⟩,
  ⟨27, 8, 23, 1008392, 1020232⟩,
  ⟨37, 8, 24, 1013204, 1019924⟩,
  ⟨31, 8, 22, 13392, 25232⟩,
  ⟨28, 8, 22, 47125, 53845⟩,
  ⟨40, 8, 0, 20362, 25226⟩,
  ⟨4, 8, 0, 32522, 37386⟩,
  ⟨26, 8, 0, 40405, 41289⟩,
  ⟨8, 8, 0, 56202, 58826⟩,
  ⟨30, 8, 0, 61202, 61676⟩,
  ⟨35, 8, 0, 66407, 66676⟩,
  ⟨4, 8, 0, 282522, 287386⟩,
  ⟨4, 8, 0, 532522, 537386⟩,
  ⟨4, 8, 0, 782522, 787386⟩,
  ⟨40, 8, 0, 1020362, 1025226⟩,
  ⟨4, 8, 0, 1032522, 1037386⟩,
  ⟨26, 8, 0, 1040405, 1041289⟩,
  ⟨8, 8, 0, 1056202, 1058826⟩,
  ⟨4, 8, 0, 1282522, 1287386⟩,
  ⟨4, 8, 0, 1532522, 1537386⟩
]
def windows2 : List AutoTSN.Window := [
  ⟨4, 8, 0, 1782522, 1787386⟩,
  ⟨29, 8, 9, 16172, 16441⟩,
  ⟨38, 9, 29, 1013136, 1019856⟩,
  ⟨20, 9, 27, 7609, 19449⟩,
  ⟨29, 9, 27, 19449, 26169⟩,
  ⟨24, 9, 27, 36177, 42897⟩,
  ⟨20, 9, 27, 507609, 519449⟩,
  ⟨20, 9, 27, 1007609, 1019449⟩,
  ⟨24, 9, 27, 1036177, 1042897⟩,
  ⟨20, 9, 27, 1507609, 1519449⟩,
  ⟨21, 9, 0, 15848, 16322⟩,
  ⟨3, 9, 0, 27522, 32386⟩,
  ⟨39, 9, 0, 39682, 44546⟩,
  ⟨9, 9, 0, 61202, 63826⟩,
  ⟨36, 9, 0, 71407, 71676⟩,
  ⟨3, 9, 0, 277522, 282386⟩,
  ⟨39, 9, 0, 289682, 294546⟩,
  ⟨21, 9, 0, 515848, 516322⟩,
  ⟨3, 9, 0, 527522, 532386⟩,
  ⟨39, 9, 0, 539682, 544546⟩,
  ⟨3, 9, 0, 777522, 782386⟩,
  ⟨39, 9, 0, 789682, 794546⟩,
  ⟨21, 9, 0, 1015848, 1016322⟩,
  ⟨3, 9, 0, 1027522, 1032386⟩,
  ⟨39, 9, 0, 1039682, 1044546⟩,
  ⟨9, 9, 0, 1061202, 1063826⟩,
  ⟨3, 9, 0, 1277522, 1282386⟩,
  ⟨39, 9, 0, 1289682, 1294546⟩,
  ⟨21, 9, 0, 1515848, 1516322⟩,
  ⟨3, 9, 0, 1527522, 1532386⟩,
  ⟨39, 9, 0, 1539682, 1544546⟩,
  ⟨3, 9, 0, 1777522, 1782386⟩,
  ⟨39, 9, 0, 1789682, 1794546⟩,
  ⟨34, 9, 28, 12847, 19567⟩
]

def windows : List AutoTSN.Window := windows0 ++ windows1 ++ windows2

def ports0 : List AutoTSN.Port := [
  -- ADAS-p1
  { src := 1, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2242, 128⟩, ⟨2242, 4376, 127⟩, ⟨4376, 5610, 0⟩, ⟨5610, 6868, 128⟩, ⟨6868, 499766, 127⟩, ⟨499766, 501000, 0⟩, ⟨501000, 501426, 128⟩, ⟨501426, 999766, 127⟩, ⟨999766, 1001000, 0⟩, ⟨1001000, 1001426, 128⟩, ⟨1001426, 1004376, 127⟩, ⟨1004376, 1005610, 0⟩, ⟨1005610, 1006426, 128⟩, ⟨1006426, 1499766, 127⟩, ⟨1499766, 1501000, 0⟩, ⟨1501000, 1501426, 128⟩, ⟨1501426, 1999766, 127⟩, ⟨1999766, 2000000, 0⟩] },
  -- BMS-p0
  { src := 23, dst := 8, base := 0, entries := [⟨0, 6444, 0⟩, ⟨6444, 13164, 128⟩, ⟨13164, 15317, 0⟩, ⟨15317, 44117, 128⟩, ⟨44117, 891957, 127⟩, ⟨891957, 1015317, 0⟩, ⟨1015317, 1037397, 128⟩, ⟨1037397, 1883084, 127⟩, ⟨1883084, 2000000, 0⟩] },
  -- CAM-FT-p1
  { src := 15, dst := 7, base := 0, entries := [⟨0, 6000, 0⟩, ⟨6000, 18160, 128⟩, ⟨18160, 118664, 127⟩, ⟨118664, 131000, 0⟩, ⟨131000, 143160, 128⟩, ⟨143160, 243664, 127⟩, ⟨243664, 256000, 0⟩, ⟨256000, 268160, 128⟩, ⟨268160, 368664, 127⟩, ⟨368664, 381000, 0⟩, ⟨381000, 393160, 128⟩, ⟨393160, 493664, 127⟩, ⟨493664, 506000, 0⟩, ⟨506000, 518160, 128⟩, ⟨518160, 618664, 127⟩, ⟨618664, 631000, 0⟩, ⟨631000, 643160, 128⟩, ⟨643160, 743664, 127⟩, ⟨743664, 756000, 0⟩, ⟨756000, 768160, 128⟩, ⟨768160, 868664, 127⟩, ⟨868664, 881000, 0⟩, ⟨881000, 893160, 128⟩, ⟨893160, 993664, 127⟩, ⟨993664, 1006000, 0⟩, ⟨1006000, 1018160, 128⟩, ⟨1018160, 1118664, 127⟩, ⟨1118664, 1131000, 0⟩, ⟨1131000, 1143160, 128⟩, ⟨1143160, 1243664, 127⟩, ⟨1243664, 1256000, 0⟩, ⟨1256000, 1268160, 128⟩, ⟨1268160, 1368664, 127⟩, ⟨1368664, 1381000, 0⟩, ⟨1381000, 1393160, 128⟩, ⟨1393160, 1493664, 127⟩, ⟨1493664, 1506000, 0⟩, ⟨1506000, 1518160, 128⟩, ⟨1518160, 1618664, 127⟩, ⟨1618664, 1631000, 0⟩, ⟨1631000, 1643160, 128⟩, ⟨1643160, 1743664, 127⟩, ⟨1743664, 1756000, 0⟩, ⟨1756000, 1768160, 128⟩, ⟨1768160, 1868664, 127⟩, ⟨1868664, 1881000, 0⟩, ⟨1881000, 1893160, 128⟩, ⟨1893160, 1993664, 127⟩, ⟨1993664, 2000000, 0⟩] },
  -- CAM-FW-p1
  { src := 10, dst := 6, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 13160, 128⟩, ⟨13160, 101504, 127⟩, ⟨101504, 113840, 0⟩, ⟨113840, 138160, 128⟩, ⟨138160, 238664, 127⟩, ⟨238664, 251000, 0⟩, ⟨251000, 263160, 128⟩, ⟨263160, 363664, 127⟩, ⟨363664, 376000, 0⟩, ⟨376000, 388160, 128⟩, ⟨388160, 488664, 127⟩, ⟨488664, 501000, 0⟩, ⟨501000, 513160, 128⟩, ⟨513160, 613664, 127⟩, ⟨613664, 626000, 0⟩, ⟨626000, 638160, 128⟩, ⟨638160, 738664, 127⟩, ⟨738664, 751000, 0⟩, ⟨751000, 763160, 128⟩, ⟨763160, 863664, 127⟩, ⟨863664, 876000, 0⟩, ⟨876000, 888160, 128⟩, ⟨888160, 988664, 127⟩, ⟨988664, 1001000, 0⟩, ⟨1001000, 1013160, 128⟩, ⟨1013160, 1101504, 127⟩, ⟨1101504, 1113840, 0⟩, ⟨1113840, 1138160, 128⟩, ⟨1138160, 1238664, 127⟩, ⟨1238664, 1251000, 0⟩, ⟨1251000, 1263160, 128⟩, ⟨1263160, 1363664, 127⟩, ⟨1363664, 1376000, 0⟩, ⟨1376000, 1388160, 128⟩, ⟨1388160, 1488664, 127⟩, ⟨1488664, 1501000, 0⟩, ⟨1501000, 1513160, 128⟩, ⟨1513160, 1613664, 127⟩, ⟨1613664, 1626000, 0⟩, ⟨1626000, 1638160, 128⟩, ⟨1638160, 1738664, 127⟩, ⟨1738664, 1751000, 0⟩, ⟨1751000, 1763160, 128⟩, ⟨1763160, 1863664, 127⟩, ⟨1863664, 1876000, 0⟩, ⟨1876000, 1888160, 128⟩, ⟨1888160, 1988664, 127⟩, ⟨1988664, 2000000, 0⟩] },
  -- CAM-RV-p0
  { src := 25, dst := 9, base := 0, entries := [⟨0, 16, 127⟩, ⟨16, 12352, 0⟩, ⟨12352, 36672, 128⟩, ⟨36672, 250016, 127⟩, ⟨250016, 262352, 0⟩, ⟨262352, 286672, 128⟩, ⟨286672, 500016, 127⟩, ⟨500016, 512352, 0⟩, ⟨512352, 536672, 128⟩, ⟨536672, 750016, 127⟩, ⟨750016, 762352, 0⟩, ⟨762352, 786672, 128⟩, ⟨786672, 1000016, 127⟩, ⟨1000016, 1012352, 0⟩, ⟨1012352, 1036672, 128⟩, ⟨1036672, 1250016, 127⟩, ⟨1250016, 1262352, 0⟩, ⟨1262352, 1286672, 128⟩, ⟨1286672, 1500016, 127⟩, ⟨1500016, 1512352, 0⟩, ⟨1512352, 1536672, 128⟩, ⟨1536672, 1750016, 127⟩, ⟨1750016, 1762352, 0⟩, ⟨1762352, 1786672, 128⟩, ⟨1786672, 2000000, 127⟩] },
  -- CAM-SL-p0
  { src := 20, dst := 8, base := 0, entries := [⟨0, 5192, 0⟩, ⟨5192, 29512, 128⟩, ⟨29512, 255016, 127⟩, ⟨255016, 267352, 0⟩, ⟨267352, 279512, 128⟩, ⟨279512, 505016, 127⟩, ⟨505016, 517352, 0⟩, ⟨517352, 529512, 128⟩, ⟨529512, 755016, 127⟩, ⟨755016, 767352, 0⟩, ⟨767352, 779512, 128⟩, ⟨779512, 992856, 127⟩, ⟨992856, 1005192, 0⟩, ⟨1005192, 1029512, 128⟩, ⟨1029512, 1255016, 127⟩, ⟨1255016, 1267352, 0⟩, ⟨1267352, 1279512, 128⟩, ⟨1279512, 1505016, 127⟩, ⟨1505016, 1517352, 0⟩, ⟨1517352, 1529512, 128⟩, ⟨1529512, 1755016, 127⟩, ⟨1755016, 1767352, 0⟩, ⟨1767352, 1779512, 128⟩, ⟨1779512, 1992856, 127⟩, ⟨1992856, 2000000, 0⟩] },
  -- CKP-p0
  { src := 5, dst := 0, base := 0, entries := [⟨0, 40714, 127⟩, ⟨40714, 53050, 0⟩, ⟨53050, 54234, 128⟩, ⟨54234, 64290, 127⟩, ⟨64290, 76626, 0⟩, ⟨76626, 78834, 128⟩, ⟨78834, 1040714, 127⟩, ⟨1040714, 1053050, 0⟩, ⟨1053050, 1054234, 128⟩, ⟨1054234, 2000000, 127⟩] },
  -- DOOR-L-p0
  { src := 24, dst := 8, base := 0, entries := [⟨0, 56679, 0⟩, ⟨56679, 63399, 128⟩, ⟨63399, 1933319, 127⟩, ⟨1933319, 2000000, 0⟩] }
]
def ports1 : List AutoTSN.Port := [
  -- DOOR-R-p1
  { src := 29, dst := 9, base := 0, entries := [⟨0, 61679, 0⟩, ⟨61679, 68399, 128⟩, ⟨68399, 1938319, 127⟩, ⟨1938319, 2000000, 0⟩] },
  -- EDU-p0
  { src := 27, dst := 9, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 12840, 128⟩, ⟨12840, 377640, 127⟩, ⟨377640, 501000, 0⟩, ⟨501000, 512840, 128⟩, ⟨512840, 877640, 127⟩, ⟨877640, 1001000, 0⟩, ⟨1001000, 1012840, 128⟩, ⟨1012840, 1377640, 127⟩, ⟨1377640, 1501000, 0⟩, ⟨1501000, 1512840, 128⟩, ⟨1512840, 1877640, 127⟩, ⟨1877640, 2000000, 0⟩] },
  -- EPS-p1
  { src := 13, dst := 6, base := 0, entries := [⟨0, 6327, 0⟩, ⟨6327, 13047, 128⟩, ⟨13047, 16322, 0⟩, ⟨16322, 40002, 128⟩, ⟨40002, 882967, 127⟩, ⟨882967, 1006327, 0⟩, ⟨1006327, 1013047, 128⟩, ⟨1013047, 1016322, 0⟩, ⟨1016322, 1040002, 128⟩, ⟨1040002, 1882967, 127⟩, ⟨1882967, 2000000, 0⟩] },
  -- IBC-p0
  { src := 18, dst := 7, base := 0, entries := [⟨0, 11322, 0⟩, ⟨11322, 29882, 128⟩, ⟨29882, 33162, 0⟩, ⟨33162, 45002, 128⟩, ⟨45002, 887962, 127⟩, ⟨887962, 1011322, 0⟩, ⟨1011322, 1029882, 128⟩, ⟨1029882, 1033162, 0⟩, ⟨1033162, 1045002, 128⟩, ⟨1045002, 1887962, 127⟩, ⟨1887962, 2000000, 0⟩] },
  -- IVI-p0
  { src := 4, dst := 0, base := 0, entries := [⟨0, 7240, 0⟩, ⟨7240, 15400, 128⟩, ⟨15400, 1994904, 127⟩, ⟨1994904, 2000000, 0⟩] },
  -- LID-F-p1
  { src := 12, dst := 6, base := 0, entries := [⟨0, 11000, 0⟩, ⟨11000, 23160, 128⟩, ⟨23160, 123664, 127⟩, ⟨123664, 136000, 0⟩, ⟨136000, 148160, 128⟩, ⟨148160, 248664, 127⟩, ⟨248664, 261000, 0⟩, ⟨261000, 273160, 128⟩, ⟨273160, 373664, 127⟩, ⟨373664, 386000, 0⟩, ⟨386000, 398160, 128⟩, ⟨398160, 498664, 127⟩, ⟨498664, 511000, 0⟩, ⟨511000, 523160, 128⟩, ⟨523160, 623664, 127⟩, ⟨623664, 636000, 0⟩, ⟨636000, 648160, 128⟩, ⟨648160, 748664, 127⟩, ⟨748664, 761000, 0⟩, ⟨761000, 773160, 128⟩, ⟨773160, 873664, 127⟩, ⟨873664, 886000, 0⟩, ⟨886000, 898160, 128⟩, ⟨898160, 998664, 127⟩, ⟨998664, 1011000, 0⟩, ⟨1011000, 1023160, 128⟩, ⟨1023160, 1123664, 127⟩, ⟨1123664, 1136000, 0⟩, ⟨1136000, 1148160, 128⟩, ⟨1148160, 1248664, 127⟩, ⟨1248664, 1261000, 0⟩, ⟨1261000, 1273160, 128⟩, ⟨1273160, 1373664, 127⟩, ⟨1373664, 1386000, 0⟩, ⟨1386000, 1398160, 128⟩, ⟨1398160, 1498664, 127⟩, ⟨1498664, 1511000, 0⟩, ⟨1511000, 1523160, 128⟩, ⟨1523160, 1623664, 127⟩, ⟨1623664, 1636000, 0⟩, ⟨1636000, 1648160, 128⟩, ⟨1648160, 1748664, 127⟩, ⟨1748664, 1761000, 0⟩, ⟨1761000, 1773160, 128⟩, ⟨1773160, 1873664, 127⟩, ⟨1873664, 1886000, 0⟩, ⟨1886000, 1898160, 128⟩, ⟨1898160, 1998664, 127⟩, ⟨1998664, 2000000, 0⟩] },
  -- OBC-p0
  { src := 22, dst := 8, base := 0, entries := [⟨0, 46354, 0⟩, ⟨46354, 58194, 128⟩, ⟨58194, 1922994, 127⟩, ⟨1922994, 2000000, 0⟩] },
  -- RAD-F-p1
  { src := 17, dst := 7, base := 0, entries := [⟨0, 29504, 127⟩, ⟨29504, 41840, 0⟩, ⟨41840, 50000, 128⟩, ⟨50000, 529504, 127⟩, ⟨529504, 541840, 0⟩, ⟨541840, 558160, 128⟩, ⟨558160, 1029504, 127⟩, ⟨1029504, 1041840, 0⟩, ⟨1041840, 1050000, 128⟩, ⟨1050000, 1529504, 127⟩, ⟨1529504, 1541840, 0⟩, ⟨1541840, 1558160, 128⟩, ⟨1558160, 2000000, 127⟩] },
  -- RAD-FL-p1
  { src := 11, dst := 6, base := 0, entries := [⟨0, 1547, 0⟩, ⟨1547, 8107, 128⟩, ⟨8107, 989211, 127⟩, ⟨989211, 1001547, 0⟩, ⟨1001547, 1008107, 128⟩, ⟨1008107, 1989211, 127⟩, ⟨1989211, 2000000, 0⟩] },
  -- RAD-FR-p1
  { src := 16, dst := 7, base := 0, entries := [⟨0, 46264, 127⟩, ⟨46264, 58600, 0⟩, ⟨58600, 65160, 128⟩, ⟨65160, 1046264, 127⟩, ⟨1046264, 1058600, 0⟩, ⟨1058600, 1065160, 128⟩, ⟨1065160, 2000000, 127⟩] },
  -- RAD-RL-p0
  { src := 21, dst := 8, base := 0, entries := [⟨0, 34296, 127⟩, ⟨34296, 46632, 0⟩, ⟨46632, 53192, 128⟩, ⟨53192, 1034296, 127⟩, ⟨1034296, 1046632, 0⟩, ⟨1046632, 1053192, 128⟩, ⟨1053192, 2000000, 127⟩] },
  -- RAD-RR-p0
  { src := 26, dst := 9, base := 0, entries := [⟨0, 39296, 127⟩, ⟨39296, 51632, 0⟩, ⟨51632, 58192, 128⟩, ⟨58192, 1039296, 127⟩, ⟨1039296, 1051632, 0⟩, ⟨1051632, 1058192, 128⟩, ⟨1058192, 2000000, 127⟩] }
]
def ports2 : List AutoTSN.Port := [
  -- SW-C-p7
  { src := 0, dst := 1, base := 0, entries := [⟨0, 3552, 127⟩, ⟨3552, 4786, 0⟩, ⟨4786, 5212, 128⟩, ⟨5212, 8552, 127⟩, ⟨8552, 9786, 0⟩, ⟨9786, 10007, 128⟩, ⟨10007, 13552, 127⟩, ⟨13552, 14786, 0⟩, ⟨14786, 15442, 128⟩, ⟨15442, 19165, 127⟩, ⟨19165, 20399, 0⟩, ⟨20399, 21615, 128⟩, ⟨21615, 24165, 127⟩, ⟨24165, 25399, 0⟩, ⟨25399, 26615, 128⟩, ⟨26615, 29165, 127⟩, ⟨29165, 30399, 0⟩, ⟨30399, 31615, 128⟩, ⟨31615, 34165, 127⟩, ⟨34165, 35399, 0⟩, ⟨35399, 36615, 128⟩, ⟨36615, 39165, 127⟩, ⟨39165, 40399, 0⟩, ⟨40399, 41615, 128⟩, ⟨41615, 44908, 127⟩, ⟨44908, 46142, 0⟩, ⟨46142, 46261, 128⟩, ⟨46261, 49908, 127⟩, ⟨49908, 51142, 0⟩, ⟨51142, 51261, 128⟩, ⟨51261, 55605, 127⟩, ⟨55605, 56839, 0⟩, ⟨56839, 57655, 128⟩, ⟨57655, 60605, 127⟩, ⟨60605, 61839, 0⟩, ⟨61839, 62495, 128⟩, ⟨62495, 65605, 127⟩, ⟨65605, 66839, 0⟩, ⟨66839, 67495, 128⟩, ⟨67495, 70605, 127⟩, ⟨70605, 71839, 0⟩, ⟨71839, 72495, 128⟩, ⟨72495, 75605, 127⟩, ⟨75605, 76839, 0⟩, ⟨76839, 77655, 128⟩, ⟨77655, 80605, 127⟩, ⟨80605, 81839, 0⟩, ⟨81839, 82060, 128⟩, ⟨82060, 144165, 127⟩, ⟨144165, 145399, 0⟩, ⟨145399, 146615, 128⟩, ⟨146615, 149165, 127⟩, ⟨149165, 150399, 0⟩, ⟨150399, 151615, 128⟩, ⟨151615, 154165, 127⟩, ⟨154165, 155399, 0⟩, ⟨155399, 156615, 128⟩, ⟨156615, 269165, 127⟩, ⟨269165, 270399, 0⟩, ⟨270399, 271615, 128⟩, ⟨271615, 274165, 127⟩, ⟨274165, 275399, 0⟩, ⟨275399, 276615, 128⟩, ⟨276615, 279165, 127⟩, ⟨279165, 280399, 0⟩, ⟨280399, 281615, 128⟩, ⟨281615, 284165, 127⟩, ⟨284165, 285399, 0⟩, ⟨285399, 286615, 128⟩, ⟨286615, 289165, 127⟩, ⟨289165, 290399, 0⟩, ⟨290399, 291615, 128⟩, ⟨291615, 394165, 127⟩, ⟨394165, 395399, 0⟩, ⟨395399, 396615, 128⟩, ⟨396615, 399165, 127⟩, ⟨399165, 400399, 0⟩, ⟨400399, 401615, 128⟩, ⟨401615, 404165, 127⟩, ⟨404165, 405399, 0⟩, ⟨405399, 406615, 128⟩, ⟨406615, 503552, 127⟩, ⟨503552, 504786, 0⟩, ⟨504786, 505212, 128⟩, ⟨505212, 519165, 127⟩, ⟨519165, 520399, 0⟩, ⟨520399, 521615, 128⟩, ⟨521615, 524165, 127⟩, ⟨524165, 525399, 0⟩, ⟨525399, 526615, 128⟩, ⟨526615, 529165, 127⟩, ⟨529165, 530399, 0⟩, ⟨530399, 531615, 128⟩, ⟨531615, 534165, 127⟩, ⟨534165, 535399, 0⟩, ⟨535399, 536615, 128⟩, ⟨536615, 539165, 127⟩, ⟨539165, 540399, 0⟩, ⟨540399, 541615, 128⟩, ⟨541615, 555605, 127⟩, ⟨555605, 556839, 0⟩, ⟨556839, 557655, 128⟩, ⟨557655, 644165, 127⟩, ⟨644165, 645399, 0⟩, ⟨645399, 646615, 128⟩, ⟨646615, 649165, 127⟩, ⟨649165, 650399, 0⟩, ⟨650399, 651615, 128⟩, ⟨651615, 654165, 127⟩, ⟨654165, 655399, 0⟩, ⟨655399, 656615, 128⟩, ⟨656615, 769165, 127⟩, ⟨769165, 770399, 0⟩, ⟨770399, 771615, 128⟩, ⟨771615, 774165, 127⟩, ⟨774165, 775399, 0⟩, ⟨775399, 776615, 128⟩, ⟨776615, 779165, 127⟩, ⟨779165, 780399, 0⟩, ⟨780399, 781615, 128⟩, ⟨781615, 784165, 127⟩, ⟨784165, 785399, 0⟩, ⟨785399, 786615, 128⟩, ⟨786615, 789165, 127⟩, ⟨789165, 790399, 0⟩, ⟨790399, 791615, 128⟩, ⟨791615, 894165, 127⟩, ⟨894165, 895399, 0⟩, ⟨895399, 896615, 128⟩, ⟨896615, 899165, 127⟩, ⟨899165, 900399, 0⟩, ⟨900399, 901615, 128⟩, ⟨901615, 904165, 127⟩, ⟨904165, 905399, 0⟩, ⟨905399, 906615, 128⟩, ⟨906615, 1003552, 127⟩, ⟨1003552, 1004786, 0⟩, ⟨1004786, 1005212, 128⟩, ⟨1005212, 1008552, 127⟩, ⟨1008552, 1009786, 0⟩, ⟨1009786, 1010007, 128⟩, ⟨1010007, 1013552, 127⟩, ⟨1013552, 1014786, 0⟩, ⟨1014786, 1015442, 128⟩, ⟨1015442, 1019165, 127⟩, ⟨1019165, 1020399, 0⟩, ⟨1020399, 1021615, 128⟩, ⟨1021615, 1024165, 127⟩, ⟨1024165, 1025399, 0⟩, ⟨1025399, 1026615, 128⟩, ⟨1026615, 1029165, 127⟩, ⟨1029165, 1030399, 0⟩, ⟨1030399, 1031615, 128⟩, ⟨1031615, 1034165, 127⟩, ⟨1034165, 1035399, 0⟩, ⟨1035399, 1036615, 128⟩, ⟨1036615, 1039165, 127⟩, ⟨1039165, 1040399, 0⟩, ⟨1040399, 1041615, 128⟩, ⟨1041615, 1044908, 127⟩, ⟨1044908, 1046142, 0⟩, ⟨1046142, 1046261, 128⟩, ⟨1046261, 1049908, 127⟩, ⟨1049908, 1051142, 0⟩, ⟨1051142, 1051261, 128⟩, ⟨1051261, 1055605, 127⟩, ⟨1055605, 1056839, 0⟩, ⟨1056839, 1057655, 128⟩, ⟨1057655, 1060605, 127⟩, ⟨1060605, 1061839, 0⟩, ⟨1061839, 1062495, 128⟩, ⟨1062495, 1065605, 127⟩, ⟨1065605, 1066839, 0⟩, ⟨1066839, 1067495, 128⟩, ⟨1067495, 1070605, 127⟩, ⟨1070605, 1071839, 0⟩, ⟨1071839, 1072495, 128⟩, ⟨1072495, 1075605, 127⟩, ⟨1075605, 1076839, 0⟩, ⟨1076839, 1077655, 128⟩, ⟨1077655, 1144165, 127⟩, ⟨1144165, 1145399, 0⟩, ⟨1145399, 1146615, 128⟩, ⟨1146615, 1149165, 127⟩, ⟨1149165, 1150399, 0⟩, ⟨1150399, 1151615, 128⟩, ⟨1151615, 1154165, 127⟩, ⟨1154165, 1155399, 0⟩, ⟨1155399, 1156615, 128⟩, ⟨1156615, 1269165, 127⟩, ⟨1269165, 1270399, 0⟩, ⟨1270399, 1271615, 128⟩, ⟨1271615, 1274165, 127⟩, ⟨1274165, 1275399, 0⟩, ⟨1275399, 1276615, 128⟩, ⟨1276615, 1279165, 127⟩, ⟨1279165, 1280399, 0⟩, ⟨1280399, 1281615, 128⟩, ⟨1281615, 1284165, 127⟩, ⟨1284165, 1285399, 0⟩, ⟨1285399, 1286615, 128⟩, ⟨1286615, 1289165, 127⟩, ⟨1289165, 1290399, 0⟩, ⟨1290399, 1291615, 128⟩, ⟨1291615, 1394165, 127⟩, ⟨1394165, 1395399, 0⟩, ⟨1395399, 1396615, 128⟩, ⟨1396615, 1399165, 127⟩, ⟨1399165, 1400399, 0⟩, ⟨1400399, 1401615, 128⟩, ⟨1401615, 1404165, 127⟩, ⟨1404165, 1405399, 0⟩, ⟨1405399, 1406615, 128⟩, ⟨1406615, 1503552, 127⟩, ⟨1503552, 1504786, 0⟩, ⟨1504786, 1505212, 128⟩, ⟨1505212, 1519165, 127⟩, ⟨1519165, 1520399, 0⟩, ⟨1520399, 1521615, 128⟩, ⟨1521615, 1524165, 127⟩, ⟨1524165, 1525399, 0⟩, ⟨1525399, 1526615, 128⟩, ⟨1526615, 1529165, 127⟩, ⟨1529165, 1530399, 0⟩, ⟨1530399, 1531615, 128⟩, ⟨1531615, 1534165, 127⟩, ⟨1534165, 1535399, 0⟩, ⟨1535399, 1536615, 128⟩, ⟨1536615, 1539165, 127⟩, ⟨1539165, 1540399, 0⟩, ⟨1540399, 1541615, 128⟩, ⟨1541615, 1555605, 127⟩, ⟨1555605, 1556839, 0⟩, ⟨1556839, 1557655, 128⟩, ⟨1557655, 1644165, 127⟩, ⟨1644165, 1645399, 0⟩, ⟨1645399, 1646615, 128⟩, ⟨1646615, 1649165, 127⟩, ⟨1649165, 1650399, 0⟩, ⟨1650399, 1651615, 128⟩, ⟨1651615, 1654165, 127⟩, ⟨1654165, 1655399, 0⟩, ⟨1655399, 1656615, 128⟩, ⟨1656615, 1769165, 127⟩, ⟨1769165, 1770399, 0⟩, ⟨1770399, 1771615, 128⟩, ⟨1771615, 1774165, 127⟩, ⟨1774165, 1775399, 0⟩, ⟨1775399, 1776615, 128⟩, ⟨1776615, 1779165, 127⟩, ⟨1779165, 1780399, 0⟩, ⟨1780399, 1781615, 128⟩, ⟨1781615, 1784165, 127⟩, ⟨1784165, 1785399, 0⟩, ⟨1785399, 1786615, 128⟩, ⟨1786615, 1789165, 127⟩, ⟨1789165, 1790399, 0⟩, ⟨1790399, 1791615, 128⟩, ⟨1791615, 1894165, 127⟩, ⟨1894165, 1895399, 0⟩, ⟨1895399, 1896615, 128⟩, ⟨1896615, 1899165, 127⟩, ⟨1899165, 1900399, 0⟩, ⟨1900399, 1901615, 128⟩, ⟨1901615, 1904165, 127⟩, ⟨1904165, 1905399, 0⟩, ⟨1905399, 1906615, 128⟩, ⟨1906615, 2000000, 127⟩] }
]
def ports3 : List AutoTSN.Port := [
  -- SW-C-p9
  { src := 0, dst := 5, base := 0, entries := [⟨0, 5245, 0⟩, ⟨5245, 17661, 128⟩, ⟨17661, 18405, 0⟩, ⟨18405, 26565, 128⟩, ⟨26565, 1992909, 127⟩, ⟨1992909, 2000000, 0⟩] },
  -- SW-C-p2
  { src := 0, dst := 4, base := 0, entries := [⟨0, 15903, 127⟩, ⟨15903, 28239, 0⟩, ⟨28239, 40399, 128⟩, ⟨40399, 47559, 0⟩, ⟨47559, 71879, 128⟩, ⟨71879, 285223, 127⟩, ⟨285223, 297559, 0⟩, ⟨297559, 309719, 128⟩, ⟨309719, 535223, 127⟩, ⟨535223, 547559, 0⟩, ⟨547559, 559719, 128⟩, ⟨559719, 785223, 127⟩, ⟨785223, 797559, 0⟩, ⟨797559, 809719, 128⟩, ⟨809719, 1015903, 127⟩, ⟨1015903, 1028239, 0⟩, ⟨1028239, 1040399, 128⟩, ⟨1040399, 1047559, 0⟩, ⟨1047559, 1071879, 128⟩, ⟨1071879, 1285223, 127⟩, ⟨1285223, 1297559, 0⟩, ⟨1297559, 1309719, 128⟩, ⟨1309719, 1535223, 127⟩, ⟨1535223, 1547559, 0⟩, ⟨1547559, 1559719, 128⟩, ⟨1559719, 1785223, 127⟩, ⟨1785223, 1797559, 0⟩, ⟨1797559, 1809719, 128⟩, ⟨1809719, 2000000, 127⟩] },
  -- SW-C-p3
  { src := 0, dst := 3, base := 0, entries := [⟨0, 5331, 0⟩, ⟨5331, 9587, 128⟩, ⟨9587, 1992995, 127⟩, ⟨1992995, 2000000, 0⟩] },
  -- SW-C-p5
  { src := 0, dst := 2, base := 0, entries := [⟨0, 3195, 127⟩, ⟨3195, 4429, 0⟩, ⟨4429, 4855, 128⟩, ⟨4855, 8195, 127⟩, ⟨8195, 9429, 0⟩, ⟨9429, 10245, 128⟩, ⟨10245, 18101, 127⟩, ⟨18101, 19335, 0⟩, ⟨19335, 19454, 128⟩, ⟨19454, 28068, 127⟩, ⟨28068, 29302, 0⟩, ⟨29302, 29421, 128⟩, ⟨29421, 33068, 127⟩, ⟨33068, 34302, 0⟩, ⟨34302, 34421, 128⟩, ⟨34421, 43068, 127⟩, ⟨43068, 44302, 0⟩, ⟨44302, 44523, 128⟩, ⟨44523, 56005, 127⟩, ⟨56005, 57239, 0⟩, ⟨57239, 57358, 128⟩, ⟨57358, 63455, 127⟩, ⟨63455, 64689, 0⟩, ⟨64689, 64808, 128⟩, ⟨64808, 68455, 127⟩, ⟨68455, 69689, 0⟩, ⟨69689, 69757, 128⟩, ⟨69757, 73455, 127⟩, ⟨73455, 74689, 0⟩, ⟨74689, 74757, 128⟩, ⟨74757, 79861, 127⟩, ⟨79861, 81095, 0⟩, ⟨81095, 81521, 128⟩, ⟨81521, 132005, 127⟩, ⟨132005, 133239, 0⟩, ⟨133239, 134455, 128⟩, ⟨134455, 503195, 127⟩, ⟨503195, 504429, 0⟩, ⟨504429, 504855, 128⟩, ⟨504855, 518101, 127⟩, ⟨518101, 519335, 0⟩, ⟨519335, 519454, 128⟩, ⟨519454, 563765, 127⟩, ⟨563765, 564999, 0⟩, ⟨564999, 565815, 128⟩, ⟨565815, 1003195, 127⟩, ⟨1003195, 1004429, 0⟩, ⟨1004429, 1004855, 128⟩, ⟨1004855, 1008195, 127⟩, ⟨1008195, 1009429, 0⟩, ⟨1009429, 1010245, 128⟩, ⟨1010245, 1018101, 127⟩, ⟨1018101, 1019335, 0⟩, ⟨1019335, 1019454, 128⟩, ⟨1019454, 1028068, 127⟩, ⟨1028068, 1029302, 0⟩, ⟨1029302, 1029421, 128⟩, ⟨1029421, 1033068, 127⟩, ⟨1033068, 1034302, 0⟩, ⟨1034302, 1034421, 128⟩, ⟨1034421, 1043068, 127⟩, ⟨1043068, 1044302, 0⟩, ⟨1044302, 1044523, 128⟩, ⟨1044523, 1056005, 127⟩, ⟨1056005, 1057239, 0⟩, ⟨1057239, 1057358, 128⟩, ⟨1057358, 1132005, 127⟩, ⟨1132005, 1133239, 0⟩, ⟨1133239, 1134455, 128⟩, ⟨1134455, 1503195, 127⟩, ⟨1503195, 1504429, 0⟩, ⟨1504429, 1504855, 128⟩, ⟨1504855, 1518101, 127⟩, ⟨1518101, 1519335, 0⟩, ⟨1519335, 1519454, 128⟩, ⟨1519454, 1563765, 127⟩, ⟨1563765, 1564999, 0⟩, ⟨1564999, 1565815, 128⟩, ⟨1565815, 2000000, 127⟩] },
  -- SW-C-p0
  { src := 0, dst := 6, base := 0, entries := [⟨0, 3007, 127⟩, ⟨3007, 4241, 0⟩, ⟨4241, 4360, 128⟩, ⟨4360, 8416, 127⟩, ⟨8416, 9650, 0⟩, ⟨9650, 9871, 128⟩, ⟨9871, 1003007, 127⟩, ⟨1003007, 1004241, 0⟩, ⟨1004241, 1004360, 128⟩, ⟨1004360, 2000000, 127⟩] },
  -- SW-C-p1
  { src := 0, dst := 7, base := 0, entries := [⟨0, 3126, 127⟩, ⟨3126, 4360, 0⟩, ⟨4360, 4479, 128⟩, ⟨4479, 8637, 127⟩, ⟨8637, 9871, 0⟩, ⟨9871, 10092, 128⟩, ⟨10092, 1003126, 127⟩, ⟨1003126, 1004360, 0⟩, ⟨1004360, 1004479, 128⟩, ⟨1004479, 2000000, 127⟩] },
  -- SW-C-p6
  { src := 0, dst := 8, base := 0, entries := [⟨0, 4905, 0⟩, ⟨4905, 5379, 128⟩, ⟨5379, 9905, 0⟩, ⟨9905, 10379, 128⟩, ⟨10379, 999970, 127⟩, ⟨999970, 1004905, 0⟩, ⟨1004905, 1005379, 128⟩, ⟨1005379, 1009922, 0⟩, ⟨1009922, 1010191, 128⟩, ⟨1010191, 1999970, 127⟩, ⟨1999970, 2000000, 0⟩] },
  -- SW-C-p10
  { src := 0, dst := 9, base := 0, entries := [⟨0, 4122, 0⟩, ⟨4122, 4596, 128⟩, ⟨4596, 4630, 127⟩, ⟨4630, 9565, 0⟩, ⟨9565, 9834, 128⟩, ⟨9834, 499187, 127⟩, ⟨499187, 504122, 0⟩, ⟨504122, 504596, 128⟩, ⟨504596, 999187, 127⟩, ⟨999187, 1004122, 0⟩, ⟨1004122, 1004596, 128⟩, ⟨1004596, 1004919, 127⟩, ⟨1004919, 1009854, 0⟩, ⟨1009854, 1010123, 128⟩, ⟨1010123, 1499187, 127⟩, ⟨1499187, 1504122, 0⟩, ⟨1504122, 1504596, 128⟩, ⟨1504596, 1999187, 127⟩, ⟨1999187, 2000000, 0⟩] },
  -- TCU-p0
  { src := 3, dst := 0, base := 0, entries := [⟨0, 32218, 127⟩, ⟨32218, 44554, 0⟩, ⟨44554, 56714, 128⟩, ⟨56714, 65674, 0⟩, ⟨65674, 78090, 128⟩, ⟨78090, 1032218, 127⟩, ⟨1032218, 1044554, 0⟩, ⟨1044554, 1056714, 128⟩, ⟨1056714, 1065674, 0⟩, ⟨1065674, 1073834, 128⟩, ⟨1073834, 2000000, 127⟩] }
]
def ports4 : List AutoTSN.Port := [
  -- VC-p0
  { src := 2, dst := 0, base := 0, entries := [⟨0, 1000, 0⟩, ⟨1000, 2328, 128⟩, ⟨2328, 5260, 127⟩, ⟨5260, 6494, 0⟩, ⟨6494, 6902, 128⟩, ⟨6902, 8742, 127⟩, ⟨8742, 9976, 0⟩, ⟨9976, 10402, 128⟩, ⟨10402, 499766, 127⟩, ⟨499766, 501000, 0⟩, ⟨501000, 501119, 128⟩, ⟨501119, 501357, 0⟩, ⟨501357, 501783, 128⟩, ⟨501783, 999766, 127⟩, ⟨999766, 1001000, 0⟩, ⟨1001000, 1001902, 128⟩, ⟨1001902, 1005328, 127⟩, ⟨1005328, 1006562, 0⟩, ⟨1006562, 1006919, 128⟩, ⟨1006919, 1499766, 127⟩, ⟨1499766, 1501000, 0⟩, ⟨1501000, 1501119, 128⟩, ⟨1501119, 1501357, 0⟩, ⟨1501357, 1501783, 128⟩, ⟨1501783, 1999766, 127⟩, ⟨1999766, 2000000, 0⟩] },
  -- ZC-FL-p2
  { src := 6, dst := 13, base := 0, entries := [⟨0, 7373, 0⟩, ⟨7373, 19213, 128⟩, ⟨19213, 884013, 127⟩, ⟨884013, 1007373, 0⟩, ⟨1007373, 1019213, 128⟩, ⟨1019213, 1884013, 127⟩, ⟨1884013, 2000000, 0⟩] },
  -- ZC-FL-p6
  { src := 6, dst := 14, base := 0, entries := [⟨0, 12884, 0⟩, ⟨12884, 34964, 128⟩, ⟨34964, 1889524, 127⟩, ⟨1889524, 2000000, 0⟩] },
  -- ZC-FL-p9
  { src := 6, dst := 0, base := 0, entries := [⟨0, 9883, 127⟩, ⟨9883, 11117, 0⟩, ⟨11117, 11773, 128⟩, ⟨11773, 14936, 127⟩, ⟨14936, 16170, 0⟩, ⟨16170, 17386, 128⟩, ⟨17386, 24936, 127⟩, ⟨24936, 26170, 0⟩, ⟨26170, 27386, 128⟩, ⟨27386, 29936, 127⟩, ⟨29936, 31170, 0⟩, ⟨31170, 31289, 128⟩, ⟨31289, 41776, 127⟩, ⟨41776, 43010, 0⟩, ⟨43010, 43129, 128⟩, ⟨43129, 127776, 127⟩, ⟨127776, 129010, 0⟩, ⟨129010, 130226, 128⟩, ⟨130226, 139936, 127⟩, ⟨139936, 141170, 0⟩, ⟨141170, 142386, 128⟩, ⟨142386, 149936, 127⟩, ⟨149936, 151170, 0⟩, ⟨151170, 152386, 128⟩, ⟨152386, 264936, 127⟩, ⟨264936, 266170, 0⟩, ⟨266170, 267386, 128⟩, ⟨267386, 274936, 127⟩, ⟨274936, 276170, 0⟩, ⟨276170, 277386, 128⟩, ⟨277386, 389936, 127⟩, ⟨389936, 391170, 0⟩, ⟨391170, 392386, 128⟩, ⟨392386, 399936, 127⟩, ⟨399936, 401170, 0⟩, ⟨401170, 402386, 128⟩, ⟨402386, 514936, 127⟩, ⟨514936, 516170, 0⟩, ⟨516170, 517386, 128⟩, ⟨517386, 524936, 127⟩, ⟨524936, 526170, 0⟩, ⟨526170, 527386, 128⟩, ⟨527386, 639936, 127⟩, ⟨639936, 641170, 0⟩, ⟨641170, 642386, 128⟩, ⟨642386, 649936, 127⟩, ⟨649936, 651170, 0⟩, ⟨651170, 652386, 128⟩, ⟨652386, 764936, 127⟩, ⟨764936, 766170, 0⟩, ⟨766170, 767386, 128⟩, ⟨767386, 774936, 127⟩, ⟨774936, 776170, 0⟩, ⟨776170, 777386, 128⟩, ⟨777386, 889936, 127⟩, ⟨889936, 891170, 0⟩, ⟨891170, 892386, 128⟩, ⟨892386, 899936, 127⟩, ⟨899936, 901170, 0⟩, ⟨901170, 902386, 128⟩, ⟨902386, 1009883, 127⟩, ⟨1009883, 1011117, 0⟩, ⟨1011117, 1011773, 128⟩, ⟨1011773, 1014936, 127⟩, ⟨1014936, 1016170, 0⟩, ⟨1016170, 1017386, 128⟩, ⟨1017386, 1024936, 127⟩, ⟨1024936, 1026170, 0⟩, ⟨1026170, 1027386, 128⟩, ⟨1027386, 1029936, 127⟩, ⟨1029936, 1031170, 0⟩, ⟨1031170, 1031289, 128⟩, ⟨1031289, 1041776, 127⟩, ⟨1041776, 1043010, 0⟩, ⟨1043010, 1043129, 128⟩, ⟨1043129, 1127776, 127⟩, ⟨1127776, 1129010, 0⟩, ⟨1129010, 1130226, 128⟩, ⟨1130226, 1139936, 127⟩, ⟨1139936, 1141170, 0⟩, ⟨1141170, 1142386, 128⟩, ⟨1142386, 1149936, 127⟩, ⟨1149936, 1151170, 0⟩, ⟨1151170, 1152386, 128⟩, ⟨1152386, 1264936, 127⟩, ⟨1264936, 1266170, 0⟩, ⟨1266170, 1267386, 128⟩, ⟨1267386, 1274936, 127⟩, ⟨1274936, 1276170, 0⟩, ⟨1276170, 1277386, 128⟩, ⟨1277386, 1389936, 127⟩, ⟨1389936, 1391170, 0⟩, ⟨1391170, 1392386, 128⟩, ⟨1392386, 1399936, 127⟩, ⟨1399936, 1401170, 0⟩, ⟨1401170, 1402386, 128⟩, ⟨1402386, 1514936, 127⟩, ⟨1514936, 1516170, 0⟩, ⟨1516170, 1517386, 128⟩, ⟨1517386, 1524936, 127⟩, ⟨1524936, 1526170, 0⟩, ⟨1526170, 1527386, 128⟩, ⟨1527386, 1639936, 127⟩, ⟨1639936, 1641170, 0⟩, ⟨1641170, 1642386, 128⟩, ⟨1642386, 1649936, 127⟩, ⟨1649936, 1651170, 0⟩, ⟨1651170, 1652386, 128⟩, ⟨1652386, 1764936, 127⟩, ⟨1764936, 1766170, 0⟩, ⟨1766170, 1767386, 128⟩, ⟨1767386, 1774936, 127⟩, ⟨1774936, 1776170, 0⟩, ⟨1776170, 1777386, 128⟩, ⟨1777386, 1889936, 127⟩, ⟨1889936, 1891170, 0⟩, ⟨1891170, 1892386, 128⟩, ⟨1892386, 1899936, 127⟩, ⟨1899936, 1901170, 0⟩, ⟨1901170, 1902386, 128⟩, ⟨1902386, 2000000, 127⟩] },
  -- ZC-FL-p5
  { src := 6, dst := 7, base := 0, entries := [⟨0, 11120, 127⟩, ⟨11120, 16055, 0⟩, ⟨16055, 16324, 128⟩, ⟨16324, 1011120, 127⟩, ⟨1011120, 1016055, 0⟩, ⟨1016055, 1016324, 128⟩, ⟨1016324, 2000000, 127⟩] },
  -- ZC-FR-p9
  { src := 7, dst := 19, base := 0, entries := [⟨0, 13105, 0⟩, ⟨13105, 35185, 128⟩, ⟨35185, 1889745, 127⟩, ⟨1889745, 2000000, 0⟩] },
  -- ZC-FR-p5
  { src := 7, dst := 18, base := 0, entries := [⟨0, 7492, 0⟩, ⟨7492, 26052, 128⟩, ⟨26052, 884132, 127⟩, ⟨884132, 1007492, 0⟩, ⟨1007492, 1026052, 128⟩, ⟨1026052, 1884132, 127⟩, ⟨1884132, 2000000, 0⟩] }
]
def ports5 : List AutoTSN.Port := [
  -- ZC-FR-p2
  { src := 7, dst := 0, base := 0, entries := [⟨0, 19936, 127⟩, ⟨19936, 21170, 0⟩, ⟨21170, 22386, 128⟩, ⟨22386, 24936, 127⟩, ⟨24936, 26170, 0⟩, ⟨26170, 26289, 128⟩, ⟨26289, 46776, 127⟩, ⟨46776, 48010, 0⟩, ⟨48010, 48129, 128⟩, ⟨48129, 51776, 127⟩, ⟨51776, 53010, 0⟩, ⟨53010, 53826, 128⟩, ⟨53826, 66936, 127⟩, ⟨66936, 68170, 0⟩, ⟨68170, 68826, 128⟩, ⟨68826, 144936, 127⟩, ⟨144936, 146170, 0⟩, ⟨146170, 147386, 128⟩, ⟨147386, 269936, 127⟩, ⟨269936, 271170, 0⟩, ⟨271170, 272386, 128⟩, ⟨272386, 394936, 127⟩, ⟨394936, 396170, 0⟩, ⟨396170, 397386, 128⟩, ⟨397386, 519936, 127⟩, ⟨519936, 521170, 0⟩, ⟨521170, 522386, 128⟩, ⟨522386, 551776, 127⟩, ⟨551776, 553010, 0⟩, ⟨553010, 553826, 128⟩, ⟨553826, 559936, 127⟩, ⟨559936, 561170, 0⟩, ⟨561170, 561986, 128⟩, ⟨561986, 644936, 127⟩, ⟨644936, 646170, 0⟩, ⟨646170, 647386, 128⟩, ⟨647386, 769936, 127⟩, ⟨769936, 771170, 0⟩, ⟨771170, 772386, 128⟩, ⟨772386, 894936, 127⟩, ⟨894936, 896170, 0⟩, ⟨896170, 897386, 128⟩, ⟨897386, 1019936, 127⟩, ⟨1019936, 1021170, 0⟩, ⟨1021170, 1022386, 128⟩, ⟨1022386, 1024936, 127⟩, ⟨1024936, 1026170, 0⟩, ⟨1026170, 1026289, 128⟩, ⟨1026289, 1046776, 127⟩, ⟨1046776, 1048010, 0⟩, ⟨1048010, 1048129, 128⟩, ⟨1048129, 1051776, 127⟩, ⟨1051776, 1053010, 0⟩, ⟨1053010, 1053826, 128⟩, ⟨1053826, 1066936, 127⟩, ⟨1066936, 1068170, 0⟩, ⟨1068170, 1068826, 128⟩, ⟨1068826, 1144936, 127⟩, ⟨1144936, 1146170, 0⟩, ⟨1146170, 1147386, 128⟩, ⟨1147386, 1269936, 127⟩, ⟨1269936, 1271170, 0⟩, ⟨1271170, 1272386, 128⟩, ⟨1272386, 1394936, 127⟩, ⟨1394936, 1396170, 0⟩, ⟨1396170, 1397386, 128⟩, ⟨1397386, 1519936, 127⟩, ⟨1519936, 1521170, 0⟩, ⟨1521170, 1522386, 128⟩, ⟨1522386, 1551776, 127⟩, ⟨1551776, 1553010, 0⟩, ⟨1553010, 1553826, 128⟩, ⟨1553826, 1559936, 127⟩, ⟨1559936, 1561170, 0⟩, ⟨1561170, 1561986, 128⟩, ⟨1561986, 1644936, 127⟩, ⟨1644936, 1646170, 0⟩, ⟨1646170, 1647386, 128⟩, ⟨1647386, 1769936, 127⟩, ⟨1769936, 1771170, 0⟩, ⟨1771170, 1772386, 128⟩, ⟨1772386, 1894936, 127⟩, ⟨1894936, 1896170, 0⟩, ⟨1896170, 1897386, 128⟩, ⟨1897386, 2000000, 127⟩] },
  -- ZC-FR-p6
  { src := 7, dst := 9, base := 0, entries := [⟨0, 27955, 127⟩, ⟨27955, 32890, 0⟩, ⟨32890, 33159, 128⟩, ⟨33159, 1027955, 127⟩, ⟨1027955, 1032890, 0⟩, ⟨1032890, 1033159, 128⟩, ⟨1033159, 2000000, 127⟩] },
  -- ZC-RL-p0
  { src := 8, dst := 23, base := 0, entries := [⟨0, 8392, 0⟩, ⟨8392, 20232, 128⟩, ⟨20232, 885032, 127⟩, ⟨885032, 1008392, 0⟩, ⟨1008392, 1020232, 128⟩, ⟨1020232, 1885032, 127⟩, ⟨1885032, 2000000, 0⟩] },
  -- ZC-RL-p4
  { src := 8, dst := 24, base := 0, entries := [⟨0, 889844, 127⟩, ⟨889844, 1013204, 0⟩, ⟨1013204, 1019924, 128⟩, ⟨1019924, 2000000, 127⟩] },
  -- ZC-RL-p10
  { src := 8, dst := 22, base := 0, entries := [⟨0, 13392, 0⟩, ⟨13392, 25232, 128⟩, ⟨25232, 47125, 0⟩, ⟨47125, 53845, 128⟩, ⟨53845, 1890032, 127⟩, ⟨1890032, 2000000, 0⟩] },
  -- ZC-RL-p1
  { src := 8, dst := 0, base := 0, entries := [⟨0, 15427, 127⟩, ⟨15427, 20362, 0⟩, ⟨20362, 25226, 128⟩, ⟨25226, 27587, 127⟩, ⟨27587, 32522, 0⟩, ⟨32522, 37386, 128⟩, ⟨37386, 40405, 0⟩, ⟨40405, 41289, 128⟩, ⟨41289, 51267, 127⟩, ⟨51267, 56202, 0⟩, ⟨56202, 58826, 128⟩, ⟨58826, 61202, 0⟩, ⟨61202, 61676, 128⟩, ⟨61676, 66407, 0⟩, ⟨66407, 66676, 128⟩, ⟨66676, 277587, 127⟩, ⟨277587, 282522, 0⟩, ⟨282522, 287386, 128⟩, ⟨287386, 527587, 127⟩, ⟨527587, 532522, 0⟩, ⟨532522, 537386, 128⟩, ⟨537386, 777587, 127⟩, ⟨777587, 782522, 0⟩, ⟨782522, 787386, 128⟩, ⟨787386, 1015427, 127⟩, ⟨1015427, 1020362, 0⟩, ⟨1020362, 1025226, 128⟩, ⟨1025226, 1027587, 127⟩, ⟨1027587, 1032522, 0⟩, ⟨1032522, 1037386, 128⟩, ⟨1037386, 1040405, 0⟩, ⟨1040405, 1041289, 128⟩, ⟨1041289, 1051267, 127⟩, ⟨1051267, 1056202, 0⟩, ⟨1056202, 1058826, 128⟩, ⟨1058826, 1277587, 127⟩, ⟨1277587, 1282522, 0⟩, ⟨1282522, 1287386, 128⟩, ⟨1287386, 1527587, 127⟩, ⟨1527587, 1532522, 0⟩, ⟨1532522, 1537386, 128⟩, ⟨1537386, 1777587, 127⟩, ⟨1777587, 1782522, 0⟩, ⟨1782522, 1787386, 128⟩, ⟨1787386, 2000000, 127⟩] },
  -- ZC-RL-p9
  { src := 8, dst := 9, base := 0, entries := [⟨0, 11237, 127⟩, ⟨11237, 16172, 0⟩, ⟨16172, 16441, 128⟩, ⟨16441, 2000000, 127⟩] },
  -- ZC-RR-p1
  { src := 9, dst := 29, base := 0, entries := [⟨0, 889776, 127⟩, ⟨889776, 1013136, 0⟩, ⟨1013136, 1019856, 128⟩, ⟨1019856, 2000000, 127⟩] },
  -- ZC-RR-p2
  { src := 9, dst := 27, base := 0, entries := [⟨0, 7609, 0⟩, ⟨7609, 26169, 128⟩, ⟨26169, 36177, 0⟩, ⟨36177, 42897, 128⟩, ⟨42897, 384249, 127⟩, ⟨384249, 507609, 0⟩, ⟨507609, 519449, 128⟩, ⟨519449, 884249, 127⟩, ⟨884249, 1007609, 0⟩, ⟨1007609, 1019449, 128⟩, ⟨1019449, 1036177, 0⟩, ⟨1036177, 1042897, 128⟩, ⟨1042897, 1384249, 127⟩, ⟨1384249, 1507609, 0⟩, ⟨1507609, 1519449, 128⟩, ⟨1519449, 1884249, 127⟩, ⟨1884249, 2000000, 0⟩] }
]
def ports6 : List AutoTSN.Port := [
  -- ZC-RR-p7
  { src := 9, dst := 0, base := 0, entries := [⟨0, 10913, 127⟩, ⟨10913, 15848, 0⟩, ⟨15848, 16322, 128⟩, ⟨16322, 22587, 127⟩, ⟨22587, 27522, 0⟩, ⟨27522, 32386, 128⟩, ⟨32386, 34747, 127⟩, ⟨34747, 39682, 0⟩, ⟨39682, 44546, 128⟩, ⟨44546, 56267, 127⟩, ⟨56267, 61202, 0⟩, ⟨61202, 63826, 128⟩, ⟨63826, 66472, 127⟩, ⟨66472, 71407, 0⟩, ⟨71407, 71676, 128⟩, ⟨71676, 272587, 127⟩, ⟨272587, 277522, 0⟩, ⟨277522, 282386, 128⟩, ⟨282386, 284747, 127⟩, ⟨284747, 289682, 0⟩, ⟨289682, 294546, 128⟩, ⟨294546, 510913, 127⟩, ⟨510913, 515848, 0⟩, ⟨515848, 516322, 128⟩, ⟨516322, 522587, 127⟩, ⟨522587, 527522, 0⟩, ⟨527522, 532386, 128⟩, ⟨532386, 534747, 127⟩, ⟨534747, 539682, 0⟩, ⟨539682, 544546, 128⟩, ⟨544546, 772587, 127⟩, ⟨772587, 777522, 0⟩, ⟨777522, 782386, 128⟩, ⟨782386, 784747, 127⟩, ⟨784747, 789682, 0⟩, ⟨789682, 794546, 128⟩, ⟨794546, 1010913, 127⟩, ⟨1010913, 1015848, 0⟩, ⟨1015848, 1016322, 128⟩, ⟨1016322, 1022587, 127⟩, ⟨1022587, 1027522, 0⟩, ⟨1027522, 1032386, 128⟩, ⟨1032386, 1034747, 127⟩, ⟨1034747, 1039682, 0⟩, ⟨1039682, 1044546, 128⟩, ⟨1044546, 1056267, 127⟩, ⟨1056267, 1061202, 0⟩, ⟨1061202, 1063826, 128⟩, ⟨1063826, 1272587, 127⟩, ⟨1272587, 1277522, 0⟩, ⟨1277522, 1282386, 128⟩, ⟨1282386, 1284747, 127⟩, ⟨1284747, 1289682, 0⟩, ⟨1289682, 1294546, 128⟩, ⟨1294546, 1510913, 127⟩, ⟨1510913, 1515848, 0⟩, ⟨1515848, 1516322, 128⟩, ⟨1516322, 1522587, 127⟩, ⟨1522587, 1527522, 0⟩, ⟨1527522, 1532386, 128⟩, ⟨1532386, 1534747, 127⟩, ⟨1534747, 1539682, 0⟩, ⟨1539682, 1544546, 128⟩, ⟨1544546, 1772587, 127⟩, ⟨1772587, 1777522, 0⟩, ⟨1777522, 1782386, 128⟩, ⟨1782386, 1784747, 127⟩, ⟨1784747, 1789682, 0⟩, ⟨1789682, 1794546, 128⟩, ⟨1794546, 2000000, 127⟩] },
  -- ZC-RR-p5
  { src := 9, dst := 28, base := 0, entries := [⟨0, 12847, 0⟩, ⟨12847, 19567, 128⟩, ⟨19567, 1889487, 127⟩, ⟨1889487, 2000000, 0⟩] }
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
