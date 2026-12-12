// 10–12 minute version of the spoken script (same slide order and speakers as speech.js).
const { speakers, qa } = require("./speech.js");
const M = speakers.M, G = speakers.G;

module.exports = {
  speakers, qa,
  slides: [
    { title: "Title", who: M, text: `
Good morning. We are Minea Eduard-Constantin and Gavril Emil-Constantin. For two plants – a DC motor in the laboratory and a vehicle drivetrain in the project – we designed predictive controllers twice: once from the state-space model and once from the input–output model. Today we compare them on the same plants and the same references.` },

    { title: "Three controllers × two plants", who: M, text: `
We compare three controllers. First, state-space MPC without constraints, which reduces to a simple gain. Second, the same controller solved as a quadratic program, so that input and output limits are respected. Third, GPC – Generalized Predictive Control – designed from the input–output model. Constraints were required only for the state-space design, so for GPC we also show simple clipping at the actuator limit.` },

    { title: "Key findings at a glance", who: M, text: `
Four messages to remember. One: without constraints, the motor controller asks for two hundred volts where only fifteen exist – the QP fixes this. Two: GPC is offset-free under disturbances; our state-space controller is not. Three: with the same horizon, both reach similar speed on the drivetrain. Four: the QP costs about a thousand times more computation.` },

    { title: "Section 1 – Plants and models", who: M, text: `
First, the plants.` },

    { title: "DC motor", who: M, text: `
The DC motor has the armature current and the speed as states, and the voltage as input. It has two real poles: a fast electrical one and a slow mechanical one. In steady state, two hundred radians per second needs only six volts – but a fast transient needs far more than the fifteen-volt limit.` },

    { title: "Drivetrain", who: M, text: `
The drivetrain is harder: the engine and the vehicle are two inertias connected by a flexible shaft. It has a lightly damped resonance at two point four hertz – the driveline shuffle – and a slow pole of about four seconds. Holding fifty radians per second at the wheel needs one hundred thirteen newton-metres: inside the theme limit of one hundred twenty, but above the plus-minus eighty in our configuration.` },

    { title: "Model validation", who: M, text: `
The state-space and input–output models give identical step responses, to machine precision. So any difference we show later comes from the controller, not from the model. Gavril will now present the methods.` },

    { title: "Section 2 – Methods", who: G, text: `
Thank you. Now the methods.` },

    { title: "State-space MPC", who: G, text: `
State-space MPC works in four steps. We predict the future states as a linear function of the future inputs. We penalise states and inputs with the weights Q, P and R. We compute the steady-state target for the current reference. And we apply only the first move of the optimal sequence. Without constraints, this is just a gain, K-one. Notice the middle row of the table: the original drivetrain gain is practically zero – we will come back to that.` },

    { title: "Constrained SS-MPC", who: G, text: `
With constraints, we solve a quadratic program at every sample. One lesson from the implementation: our first version limited the correction instead of the real input, so the plant could receive much more than allowed. We fixed it by optimising the absolute input, in one consistent coordinate system.` },

    { title: "GPC", who: G, text: `
GPC starts from the CARIMA input–output model. The term D, equal to one minus z to the minus one, models the disturbance as integrated noise. Two Diophantine equations give the prediction of the output. Minimising the tracking error plus lambda times the control increments gives an analytical law, which we implement as an RST polynomial controller. Thanks to D, there is an integrator in the loop, so the controller is offset-free by construction.` },

    { title: "Structural differences", who: G, text: `
In short: state-space MPC needs the full state and handles constraints naturally, but it relies on an exact model to avoid steady-state error. GPC needs only the output and has integral action built in, but its basic law ignores constraints. Minea will show the laboratory results.` },

    { title: "Section 3 – Laboratory results", who: M, text: `
On the motor, the reference is one hundred, then two hundred radians per second.` },

    { title: "DC motor: four controllers", who: M, text: `
Unconstrained state-space MPC, in teal, settles in three samples – but needs two hundred volts, off this scale. GPC, in orange, needs forty. Both constrained variants – the QP in dark blue and clipped GPC in yellow – stay inside plus-minus fifteen volts, with similar settling.` },

    { title: "DC motor: metrics", who: M, text: `
In numbers: the QP has less than one percent overshoot and the lowest error of the constrained variants, at about one millisecond per step – still twenty times below the sampling period.` },

    { title: "DC motor: regulation", who: M, text: `
Starting from one hundred radians per second, the unconstrained law brakes with more than two hundred volts. The QP holds minus fifteen volts and settles in one hundred forty milliseconds instead of sixty.` },

    { title: "DC motor: GPC validation case", who: M, text: `
With the course settings, GPC reproduces the reference validation figure: seven percent overshoot, a four-volt peak and zero steady-state error.` },

    { title: "DC motor: R and λ", who: M, text: `
A larger R or lambda gives a smaller voltage – but no weight brings it down to fifteen volts. Tuning alone cannot replace constraints.` },

    { title: "DC motor: horizon", who: M, text: `
State-space MPC converges already at a horizon of three. For GPC, longer horizons reduce overshoot but delay the response, because our set-point has no preview. Gavril continues with the drivetrain.` },

    { title: "Section 4 – Project results", who: G, text: `
On the drivetrain, the wheel-speed reference is twenty, then fifty radians per second.` },

    { title: "Drivetrain: diagnosing the SS tuning", who: G, text: `
The original weights gave an almost zero gain: the controller simply waited for the vehicle, and did not settle within fifteen seconds. And with plus-minus eighty newton-metres, fifty radians per second is unreachable. So we re-tuned: a weight on the wheel speed and a one-second horizon – the same as GPC.` },

    { title: "Drivetrain: SS-MPC vs GPC", who: G, text: `
With equal horizons, state-space MPC settles in one point eight seconds, GPC in two point four, with three percent overshoot. But state-space MPC starts with a seven-hundred newton-metre spike, while GPC rises smoothly to four hundred ten. Both are far above the one-hundred-twenty limit.` },

    { title: "Drivetrain: torque limited to 0…120 N·m", who: G, text: `
Limited to zero to one hundred twenty, the QP and clipped GPC behave almost identically. Both need about nine seconds to reach fifty – a physical limit of the engine. The QP has no overshoot, a lower error, and a guarantee that clipping does not give.` },

    { title: "Drivetrain: trade-offs", who: G, text: `
The horizon must cover the slow dynamics: about half a second for state-space MPC, and fifty samples for GPC to damp the resonance. Lambda trades speed against torque.` },

    { title: "Robustness", who: G, text: `
This is the key difference. Under a constant disturbance, GPC returns exactly to the reference, while state-space MPC keeps an offset of about half a radian per second, on both plants. The same happens with wrong model parameters.` },

    { title: "Torque-rate limit and computational cost", who: G, text: `
No controller meets the torque-rate limit yet – that needs extra rows in the QP. And the QP costs one to two milliseconds per sample, versus microseconds for the linear laws.` },

    { title: "Overall comparison", who: G, text: `
Overall: similar speed with similar horizons; limits respected only with constraints; zero offset only with GPC; milliseconds only for the QP. No method wins every column.` },

    { title: "Our verdict", who: M, text: `
So: choose state-space MPC when limits must be guaranteed and the states are available. Choose GPC when only the output is measured and robustness to offsets matters. With equal horizons, performance is similar – the real choice is guaranteed constraints versus built-in robustness.` },

    { title: "Conclusions and next steps", who: M, text: `
Both methods are implemented and validated against the course. Next, we want an offset-free state-space controller, the torque-rate constraint, constrained GPC with reference preview, and a Kalman filter for the states.` },

    { title: "Thank you", who: `${M} and ${G}`, text: `
Thank you for your attention – we are happy to take your questions.` },
  ],
};
