// Spoken script for MPC_SS_vs_IO_presentation.pptx — one entry per slide, in order.
// Used by build_deck.js (speaker notes) and export_speech.js (printable script).
const M = "Minea Eduard-Constantin";
const G = "Gavril Emil-Constantin";

module.exports = {
  speakers: { M, G },
  slides: [
    // ---------------------------------------------------------------- 1
    { title: "Title", who: M, sec: 40, text: `
Good morning. My name is Minea Eduard-Constantin, and together with my colleague Gavril Emil-Constantin we will present our work for Modelling and Predictive Control.

The topic is model predictive control applied to two processes: a DC motor, which was our laboratory plant, and a vehicle drivetrain, which was our project. For each plant we designed two predictive controllers – one starting from the state-space model and one starting from the input–output model – and the goal of this presentation is to compare them honestly, on the same plants and the same references.` },

    // ---------------------------------------------------------------- 2
    { title: "Three controllers × two plants", who: M, sec: 50, text: `
This slide is the map of the whole study.

On the columns we have the three controllers we actually implemented. First, state-space MPC without constraints, which reduces to an explicit gain. Second, the same state-space MPC, but solved as a quadratic program at every sample, so that input and output limits are respected. And third, the input–output controller, GPC, built from the Diophantine equations and implemented as an RST polynomial controller.

On the rows we have the two plants, with the settings we used: a horizon of three samples for the motor, and a one-second horizon for the drivetrain.

One remark: the assignment asked for constraints only in the state-space design. So for GPC we show the unconstrained law, and also what happens if we simply clip the command at the actuator limits.` },

    // ---------------------------------------------------------------- 3
    { title: "Key findings at a glance", who: M, sec: 60, text: `
Before the details, here are the four messages we want you to remember.

First, constraints work. Without them, the state-space controller asks the DC motor for two hundred volts on a simple reference step. The actuator only has fifteen. The QP version stays inside the limit.

Second, GPC is offset-free. Because its noise model contains an integrator, it removes constant disturbances completely, while our state-space controller keeps a small steady-state error.

Third, when the two families get a comparable horizon, they reach comparable speed: one point eight seconds versus two point four seconds on the drivetrain.

And fourth, guaranteed constraints have a price: solving a QP costs around a millisecond per sample, about a thousand times more than an explicit control law.

We will now show where each of these numbers comes from.` },

    // ---------------------------------------------------------------- 4
    { title: "Section 1 – Plants and models", who: M, sec: 10, text: `
We start with the two processes and the two ways of modelling them.` },

    // ---------------------------------------------------------------- 5
    { title: "DC motor", who: M, sec: 65, text: `
The laboratory plant is an armature-controlled DC motor. We have the electrical equation of the armature circuit and the mechanical torque balance, with the load torque set to zero. The states are the armature current and the rotor speed; the input is the armature voltage and the controlled output is the speed.

On the right you see what matters for control. There are two real poles: a fast electrical one, at minus twenty-six, and a slow mechanical one, at minus two point three. The DC gain is about thirty-four radians per second per volt, so holding two hundred radians per second needs only about six volts in steady state.

The I/O model is obtained by zero-order-hold discretisation at twenty milliseconds: a second-order A polynomial, a two-coefficient B polynomial, and no extra dead time.

The implication is important for everything that follows: the fast current pole allows the controller to move the speed in a few samples – but only by applying voltages far above the fifteen-volt limit.` },

    // ---------------------------------------------------------------- 6
    { title: "Drivetrain", who: M, sec: 70, text: `
The project plant is a two-mass model of a vehicle drivetrain with the clutch engaged. On one side we have the engine and gearbox inertia, on the other side the wheels and the vehicle mass, connected by a flexible shaft. The input is the engine torque, the output is the wheel speed, and the third state is the axle wrap – the twist of the shaft.

This plant is much harder. It has a pair of lightly damped poles: a resonance at two point four hertz with damping of only seven percent. This is the well-known driveline shuffle. On top of that there is a slow pole with a time constant of about four seconds.

One number we want you to keep in mind: to hold fifty radians per second at the wheel, the engine must deliver one hundred thirteen point six newton-metres continuously. That is inside the theme limit of one hundred twenty, but outside the plus-minus eighty that was written in our configuration file. We will come back to this.` },

    // ---------------------------------------------------------------- 7
    { title: "Model validation", who: M, sec: 40, text: `
Before designing anything, we validated the models, which was the first stage of the assignment.

We simulated the discrete state-space model and the discrete transfer function, which were built independently from the same physical parameters. The two curves are on top of each other, and the largest difference is of the order of ten to the minus thirteen – machine precision.

This is what makes the comparison fair: both controller families are designed from exactly the same plant. So any difference you see later comes from the controller, not from the model.

With this, I hand over to my colleague for the control methods.` },

    // ---------------------------------------------------------------- 8
    { title: "Section 2 – Methods", who: G, sec: 10, text: `
Thank you. I will now present the three formulations as we implemented them.` },

    // ---------------------------------------------------------------- 9
    { title: "State-space MPC", who: G, sec: 75, text: `
State-space MPC follows four steps.

One: prediction. We stack the future states over the horizon, and they depend linearly on the current state and on the sequence of future inputs, through the matrices Phi and Gamma.

Two: the cost. We penalise the states with Q, the terminal state with P, and the inputs with R. In condensed form this gives a quadratic function with Hessian G and linear term F.

Three: the target. For tracking, we solve the steady-state equations to find the state and input that hold the output exactly at the reference, and we recompute them at every set-point change.

Four: the control law. Without constraints the optimum is linear, and by the receding-horizon principle we apply only the first move. So the controller is just a gain K-one acting on the deviation from the target.

The table shows the actual gains. Look at the middle row: with the original drivetrain weights the gain is of the order of ten to the minus six – practically zero. We will explain this in the project part.` },

    // ---------------------------------------------------------------- 10
    { title: "Constrained SS-MPC", who: G, sec: 75, text: `
When constraints are added, there is no closed-form solution anymore, so we solve a quadratic program at every sample with quadprog.

The constraints on input and output are written per stage, stacked over the horizon, and through the prediction model they become one set of linear inequalities: J times U less or equal to c plus W times x.

On the right is a lesson we learned the hard way. Our first version optimised the deviation from the steady-state input, but kept the physical bounds unchanged. The result was that the QP limited the correction, not the actual voltage. For example, with a steady input of one hundred thirteen and a limit of one hundred fifty, the plant could receive more than two hundred sixty.

The fix was to use one coordinate system consistently: we optimise the absolute input, we shift only the linear term of the cost, and we apply the first element directly. This matches the course matrices literally, and the bounds no longer depend on the reference.` },

    // ---------------------------------------------------------------- 11
    { title: "GPC", who: G, sec: 80, text: `
The input–output controller starts from the CARIMA model. The key choice is D equal to one minus z to the minus one, which means the disturbance is modelled as integrated noise.

From this model we solve two Diophantine equations recursively. The first separates the future noise from what is known at time t; the second separates the effect of future inputs from past inputs. Together, they give the prediction in matrix form: the forced response G times the future control increments, plus the free response.

The cost penalises the tracking error and, weighted by lambda, the control increments. The optimum is analytical, and again only the first row is used, so the controller can be written once and for all as three polynomials R, S and T.

Why is GPC offset-free? Because of D, there is an integrator in the loop, and in steady state S of one equals T of one. Our designs confirm this numerically, for both plants. We also verified every Diophantine solution against the original identity.` },

    // ---------------------------------------------------------------- 12
    { title: "Structural differences", who: G, sec: 60, text: `
This table summarises the structural differences, and it explains most of the results we will show.

The state-space controller uses the physical states and needs all of them measured. GPC uses only the output and the past inputs.

The tuning knobs are different: horizon and the weights Q, P and R on one side; horizons and lambda on the other.

The way they avoid steady-state error is fundamentally different: the state-space controller relies on an exact steady-state target, so it needs an exact model; GPC has a structural integrator.

Constraints are natural in the state-space formulation, and absent from the analytical GPC law.

So, in short: state-space MPC is transparent and constraint-ready, while GPC is robust to offsets and works with output feedback only.

Now my colleague will present the laboratory results.` },

    // ---------------------------------------------------------------- 13
    { title: "Section 3 – Laboratory results", who: M, sec: 10, text: `
For the DC motor, all controllers track the same reference: one hundred radians per second, then two hundred at one second.` },

    // ---------------------------------------------------------------- 14
    { title: "DC motor: four controllers", who: M, sec: 70, text: `
On the left is the rotor speed, on the right the armature voltage.

The unconstrained state-space controller, in teal, is extremely fast – it settles in three samples. But its voltage is off the scale of the right plot: about two hundred volts, thirteen times the allowed value.

GPC, in orange, is gentler, but still asks for forty volts.

The two constrained variants – the QP in dark blue and GPC with clipping in yellow – both stay inside plus-minus fifteen volts, the red dashed lines. The difference is in how they get there: the QP plans with the limit over the whole horizon, while clipping simply cuts the command after the controller has computed it. On this plant both give similar settling.` },

    // ---------------------------------------------------------------- 15
    { title: "DC motor: metrics", who: M, sec: 55, text: `
Here are the numbers behind the plot.

The unconstrained state-space controller has ten percent overshoot and settles in sixty milliseconds, but it violates the voltage limit. GPC has seven percent overshoot and settles in one hundred sixty milliseconds, also violating the limit.

Both constrained variants respect the limit. The QP has less than one percent overshoot and slightly lower integral error than clipped GPC.

The last column is the computation time. The linear laws need a few microseconds; the QP needs about one millisecond. That is still twenty times below the twenty-millisecond sampling period, so it is perfectly feasible in real time here.` },

    // ---------------------------------------------------------------- 16
    { title: "DC motor: regulation", who: M, sec: 45, text: `
This is the second laboratory scenario: the motor starts at one hundred radians per second with two amperes of current, and must be brought to rest.

This is a pure regulation problem, solved directly from the measured state. The unconstrained law brakes with more than two hundred volts. The constrained one stays at minus fifteen volts for about a tenth of a second, and settles in one hundred forty milliseconds instead of sixty.

GPC is not shown here, because it assumes a known input–output history and starts from zero initial conditions. This scenario is specific to the state-space design.` },

    // ---------------------------------------------------------------- 17
    { title: "DC motor: GPC validation case", who: M, sec: 45, text: `
This is GPC with exactly the settings from the course validation case: horizon three, lambda zero point eight, and a reference from ten to twenty radians per second.

We obtain seven percent overshoot, settling in one hundred sixty milliseconds, a voltage peak just under four volts, and zero steady-state error. This reproduces the shape of the reference figure in the laboratory theme, so we are confident the implementation is correct.

Since the plant is linear, the larger reference used on the previous slides is simply this response scaled by ten.` },

    // ---------------------------------------------------------------- 18
    { title: "DC motor: R and λ", who: M, sec: 55, text: `
Here we varied the weight on the control effort: R for the state-space controller, lambda for GPC.

For both controllers, a larger weight means a smaller voltage peak: from almost four hundred volts down to fifty for state-space, and from about one hundred down to twenty-seven for GPC.

Two observations. For state-space MPC, R equal to zero point two gives the fastest closed-loop poles – an almost dead-beat design. For GPC, a very large lambda makes the loop sluggish and more oscillatory, with overshoot reaching thirty-six percent.

But the main point is in the italic line: even with the largest weights, no controller meets fifteen volts on a hundred-radian step. Tuning alone is not enough; the explicit constraint is necessary.` },

    // ---------------------------------------------------------------- 19
    { title: "DC motor: horizon", who: M, sec: 55, text: `
Now the effect of the horizon.

For state-space MPC, the gain is practically unchanged from N equal to three upwards. The spectral radius converges to zero point two zero nine. With P equal to Q, the finite-horizon solution approaches the infinite-horizon one very quickly, so a longer horizon only makes the QP bigger.

For GPC, the horizon matters more. A horizon of two is oscillatory, with nineteen percent overshoot. Longer horizons reduce overshoot to about five percent, but the settling time grows. This comes from our implementation: the set-point is used as the future reference without any preview, so a step is seen gradually, through the T polynomial. With reference preview this delay would disappear – it is on our list of next steps.

I now hand over to my colleague for the drivetrain.` },

    // ---------------------------------------------------------------- 20
    { title: "Section 4 – Project results", who: G, sec: 10, text: `
Thank you. On the drivetrain, the reference is a wheel speed of twenty radians per second, then fifty at fifteen seconds.` },

    // ---------------------------------------------------------------- 21
    { title: "Drivetrain: diagnosing the SS tuning", who: G, sec: 70, text: `
Before comparing the families, we had to diagnose our own state-space configuration.

The original weights penalise only the axle wrap, with a coefficient of ten to the minus three. The result, in purple, is a gain of the order of ten to the minus six. The closed-loop pole is exactly the open-loop slow pole. In other words, the controller only applies the steady-state torque and waits for the vehicle to accelerate by itself. It has not settled even after fifteen seconds.

The grey curve shows the second problem. With the plus-minus eighty newton-metre bound from the configuration, fifty radians per second is simply not reachable: it needs one hundred thirteen point six newton-metres. The QP saturates and stays fifteen radians per second below the set-point.

So we re-tuned: weight one hundred on the wheel speed and a one-second horizon – the same horizon as GPC. That is the teal curve, and it is what we compare from now on.` },

    // ---------------------------------------------------------------- 22
    { title: "Drivetrain: SS-MPC vs GPC", who: G, sec: 70, text: `
With comparable horizons, the two families behave similarly.

State-space MPC settles in one point eight seconds with practically no overshoot. GPC settles in two point four seconds with three percent overshoot.

The right plot shows the difference in actuation. State-space MPC starts each step with a torque spike of almost seven hundred newton-metres, because its cost penalises the level of the input, not its change. GPC penalises the increments, so its torque rises smoothly – a hundred times smaller change per sample – but it still reaches four hundred ten.

Both are far above the one hundred twenty newton-metre engine limit, the red dashed line. On this plant constraints are not optional.` },

    // ---------------------------------------------------------------- 23
    { title: "Drivetrain: torque limited to 0…120 N·m", who: G, sec: 65, text: `
So we applied the theme's torque range, zero to one hundred twenty newton-metres.

The QP version of state-space MPC and GPC with clipping now behave almost identically. Both ride the upper limit and reach fifty radians per second after about nine seconds. This is a physical limit, not a controller limit: the steady torque of one hundred thirteen leaves only about six newton-metres for acceleration.

The QP has no overshoot and about thirteen percent lower integral error. With the plus-minus eighty bound, in grey, the second set-point is again unreachable.

Clipping works acceptably here because the limit is active mostly in one direction. But only the QP gives a guarantee; clipping does not.` },

    // ---------------------------------------------------------------- 24
    { title: "Drivetrain: trade-offs", who: G, sec: 55, text: `
Unlike the DC motor, the horizon matters for both families here, because of the slow pole and the resonance.

For state-space MPC, a horizon of one tenth of a second gives eight and a half seconds of settling. From about half a second of horizon, it saturates at around one point eight seconds.

GPC needs a horizon of at least fifty samples to damp the shuffle mode. With ten to twenty-five samples the overshoot is between thirty-three and forty-eight percent.

And lambda moves GPC along a speed-versus-torque curve: from almost nine hundred newton-metres and one point six seconds, to about two hundred newton-metres and twelve seconds.` },

    // ---------------------------------------------------------------- 25
    { title: "Robustness", who: G, sec: 70, text: `
Now the most important structural difference: robustness. These tests go beyond the assignment.

On the left, the motor receives a constant disturbance of minus one volt at half a second. On the right, the drivetrain loses ten newton-metres at seven and a half seconds.

In both cases GPC, in orange, dips and then returns exactly to the reference. State-space MPC, in teal, settles at a new value: half a radian per second below on the motor, and almost the same on the drivetrain. The reason is that it still steers towards the nominal target, which is no longer the true equilibrium.

The table shows the same effect for parameter errors – heavier rotor, larger resistance, heavier vehicle, softer shaft. GPC always has zero offset; it only pays with more overshoot.

The standard remedy for state-space MPC is a disturbance observer or an incremental formulation – again, on our next-steps list.` },

    // ---------------------------------------------------------------- 26
    { title: "Torque-rate limit and computational cost", who: G, sec: 55, text: `
Two more aspects.

On the left: the project theme also limits the torque rate to two and a half newton-metres per sample. Note the logarithmic scale. None of our controllers satisfies it. GPC, which penalises increments, is closest, at about twice the bound. Respecting it properly requires adding rate constraints to the QP, which is our main open item.

On the right: computation time per sample. The explicit gain and the RST law need between half a microsecond and a few microseconds. The QP needs one millisecond on the motor and almost two on the drivetrain, with one hundred decision variables. That is still below the ten-millisecond sampling period, but three orders of magnitude more.` },

    // ---------------------------------------------------------------- 27
    { title: "Overall comparison", who: G, sec: 55, text: `
This table brings everything together. It is best read column by column.

Speed: comparable when the horizons are comparable.

Input limit: only the constrained variants respect it.

Zero offset under disturbance: only GPC.

Time per step: only the QP costs milliseconds.

No single method wins every column. That is, in one sentence, the conclusion of our comparison. My colleague will close with our verdict.` },

    // ---------------------------------------------------------------- 28
    { title: "Our verdict", who: M, sec: 55, text: `
So, which one should you choose?

Choose state-space MPC when hard limits must be guaranteed, when the states are measured or can be estimated, when the physical states are meaningful – like the torsion of the drivetrain – or when you need to regulate from an arbitrary initial state. If you need offset-free tracking, add integral action through a disturbance model.

Choose GPC when only the output is measured or the model comes from identification, when offset-free behaviour under disturbances is essential, when smooth actuation matters, or when you want a fixed, cheap controller for an embedded target – and the constraints are mild.

The bottom line: with equal horizons, nominal performance is similar. The deciding factors are guaranteed constraints on one side, and structural robustness on the other.` },

    // ---------------------------------------------------------------- 29
    { title: "Conclusions and next steps", who: M, sec: 60, text: `
To conclude.

One: we implemented both routes from first principles – the prediction matrices and the Diophantine recursion – and validated them against the course figures.

Two: constraints matter on both plants; the unconstrained designs ask for many times the available input.

Three: state-space MPC tracks well only with the right weights and horizon. Our original drivetrain tuning was effectively open loop, and finding that was itself a useful result.

Four: GPC gives offset-free behaviour that our state-space controller lacks, while the QP is the only formulation with guaranteed limits.

As next steps, we want to make the state-space controller offset-free, encode the remaining project constraints – especially the torque rate – add constraint handling and reference preview to GPC, and add a Kalman filter so that the state-space controller needs only the measured speed.` },

    // ---------------------------------------------------------------- 30
    { title: "Thank you", who: `${M} and ${G}`, sec: 20, text: `
MINEA: Thank you for your attention. Every figure in this presentation can be regenerated by one MATLAB script from our repository.

GAVRIL: We are happy to answer your questions.` },
  ],

  // likely questions, for rehearsal (not spoken)
  qa: [
    { q: "Why does SS-MPC have an offset but GPC does not?", a: "SS-MPC steers to a target (x∞, u∞) computed from the nominal model; a disturbance or model error moves the true equilibrium, so the target is wrong. GPC's D = 1 − z⁻¹ puts an integrator in the loop: in steady state S(1)·y = T(1)·w with S(1) = T(1), so y = w regardless of the disturbance." },
    { q: "Why did you re-tune the drivetrain SS-MPC?", a: "The stored weights (Q = P = diag(0, 0, 10⁻³), R = 0.2) give a gain of about 10⁻⁶, so the loop was effectively open. Weighting the wheel speed (100) with a 1 s horizon gives a fair comparison with GPC, which also predicts 1 s ahead." },
    { q: "Why did you use 0–120 N·m instead of ±80 N·m?", a: "0–120 N·m is the range given in the project theme. With ±80 N·m the 50 rad/s set-point needs 113.6 N·m in steady state, which is infeasible; we show both." },
    { q: "Is clipping GPC as good as a QP?", a: "On these plants the results are close, because the limit is active mostly in one direction. Clipping gives no guarantee, though: the controller does not know about the limit and can wind up. The QP plans with the limit over the whole horizon." },
    { q: "Why doesn't any controller respect |ΔTe| ≤ 2.5 N·m?", a: "That constraint is not encoded yet. It needs Δu rows in the QP (or a constrained GPC). It is our main open item." },
    { q: "Why does GPC settling grow with hp?", a: "Our implementation feeds the current set-point as w(t + hp) without preview, so a step enters gradually through T(z⁻¹). With a known future reference the lag would disappear." },
    { q: "Are the computation times realistic?", a: "They are MATLAB wall-clock averages, so only indicative. The ratio (about 1000× between QP and explicit laws) is the meaningful part, and all are below the sampling period." },
    { q: "How did you validate the implementations?", a: "Discrete SS and TF step responses agree to ~10⁻¹³; each Diophantine solution is checked against its identity (residual < 10⁻⁸); the lab GPC case reproduces the course validation figure; with no active constraint the QP reproduces the unconstrained law." },
  ],
};
