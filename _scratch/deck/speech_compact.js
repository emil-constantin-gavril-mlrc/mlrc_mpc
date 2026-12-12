// ~10–11 minute spoken script for the compact 14-slide deck (MPC_SS_vs_IO_presentation.pptx).
const { speakers, qa } = require("./speech.js");
const M = speakers.M, G = speakers.G;

module.exports = {
  speakers, qa,
  slides: [
    { title: "Title", who: M, text: `
Good morning. We are Minea Eduard-Constantin and Gavril Emil-Constantin. Our work is about predictive control: we built two kinds of predictive controllers, for two different machines, and compared them. The question we want to answer is simple – which one should you use, and when?` },

    { title: "Predictive control in one picture", who: M, text: `
First, what is predictive control? It works like a good driver. The controller has a model of the machine, so it can predict how the machine will respond in the next moments. Using that prediction, it plans the best sequence of commands – reach the target, but without overusing the actuator. Then it applies only the first command, measures again, and re-plans. This happens every ten to twenty milliseconds.

The only real difference between the methods we compare is which model they use to look ahead.` },

    { title: "Two ways to look ahead", who: M, text: `
There are two ways to build that model.

The state-space approach has an inside view: it tracks the internal quantities of the machine, like current, speeds or the twist of a shaft. Its big advantage is that it can plan directly with the physical limits – the version that solves an optimisation at every step, called QP, guarantees them. The downside: it needs all those internal quantities, and it hits the target exactly only if the model is exact.

The second approach is GPC – Generalized Predictive Control. It has an outside view: it only uses the history of commands and measured outputs. It has built-in integral action, so it never keeps a lasting error, and it produces smooth commands. But in its standard form it does not know about the limits.` },

    { title: "Two test machines", who: M, text: `
We tested both on two machines.

In the lab, a DC motor: we command the voltage, we control the speed, and the voltage is limited to fifteen volts. It is very fast and easy to move – which tempts a controller to ask for far more voltage than exists.

In the project, a vehicle drivetrain: we command the engine torque and control the wheel speed, with the engine limited to one hundred twenty newton-metres. This one is harder: the shaft is springy and oscillates, the car is heavy and slow, and just holding fifty radians per second already needs one hundred fourteen newton-metres.` },

    { title: "What we found, in one slide", who: M, text: `
Here are our four findings.

One: limits must be built in. Without them, the motor controller asks for two hundred volts where only fifteen exist.

Two: GPC shrugs off disturbances – it always returns exactly to the target.

Three: with the same look-ahead, both methods are similarly fast – about two seconds on the drivetrain.

Four: guarantees cost computation – the QP is about a thousand times slower, but still fast enough.

Let me show you the evidence, starting with the motor.` },

    { title: "DC motor: without limits, it asks for 200 V", who: M, text: `
Here the motor must go to one hundred, then two hundred radians per second.

The unconstrained state-space controller, in teal, is the fastest – but it needs two hundred volts, which doesn't even fit on the right-hand chart. GPC, in orange, is gentler but still needs forty. Both versions that respect the limit – the QP in dark blue and GPC with clipping in yellow – stay inside fifteen volts and still reach the target in about a fifth of a second.

Gavril will now take you to the drivetrain.` },

    { title: "Drivetrain: the right tuning makes all the difference", who: G, text: `
Thank you. On the drivetrain we first learned a lesson about tuning.

Our original settings, in purple, focused only on the twist of the shaft. The controller barely reacted, and after fifteen seconds the car still was not at the target speed. Once we told the controller to care about the wheel speed, and to look one second ahead, the same method, in teal, reached the target in under two seconds.` },

    { title: "Drivetrain: same look-ahead, similar speed", who: G, text: `
Now both methods with the same one-second look-ahead.

State-space MPC reaches the target in one point eight seconds, GPC in two point four, with a small overshoot. The difference is in how they use the engine: state-space MPC starts with a sharp spike of seven hundred newton-metres, while GPC raises the torque smoothly. But both are far above the one-hundred-twenty limit, so on this machine, limits are not optional.` },

    { title: "With the real engine limit", who: G, text: `
So we applied the real engine limit.

Now the QP version and GPC with clipping behave almost the same. Both need about nine seconds to reach fifty radians per second – and that is not the controller's fault: holding that speed already takes one hundred fourteen of the one hundred twenty newton-metres, so there is very little left to accelerate. The QP has no overshoot and, more importantly, a guarantee; clipping just cuts the command.` },

    { title: "Disturbances", who: G, text: `
This is the clearest difference between the two methods. We suddenly took away one volt from the motor, and ten newton-metres from the engine.

GPC, in orange, dips and comes back exactly to the target. State-space MPC, in teal, settles slightly below – about half a radian per second, on both machines. That is because GPC has integral action built in: it keeps correcting until the error is zero. We saw the same when the model parameters were wrong.` },

    { title: "Smoothness and computing cost", who: G, text: `
Two practical aspects.

On the left, the biggest torque jump in one step – note the logarithmic scale. GPC is by far the smoothest, because it penalises changes in torque. The project also asks for a maximum change of two and a half newton-metres per step, which no controller meets yet – that is on our list.

On the right, computing time. The simple laws take about a microsecond; the QP takes about two milliseconds. That is a thousand times more, but still well within the ten-millisecond step.` },

    { title: "Scorecard", who: G, text: `
Putting it all together.

All three are fast. Only the QP version guarantees the actuator limit. Only GPC has zero lasting error, gives the smoothest commands and needs only the measured output.

So the bottom line: performance is similar. Choose state-space MPC with QP when the limits must be guaranteed; choose GPC when robustness and simplicity matter most. Minea will conclude.` },

    { title: "Conclusions and next steps", who: M, text: `
To conclude: we built both methods from scratch and checked them against the course results. We learned that limits matter, that tuning matters, and that there is no universal winner.

Next, we want to give the state-space controller integral action, add the torque-change limit, teach GPC about the limits, and estimate the internal states from the speed alone.` },

    { title: "Thank you", who: `${M} and ${G}`, text: `
Thank you for your attention. We are happy to take your questions – and we have a backup deck with all the technical details.` },
  ],
};
