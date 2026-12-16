# Speech – Model Predictive Control of a DC Motor and a Vehicle Drivetrain

State-space MPC vs input–output MPC (GPC) · Gavril Emil-Constantin & Minea Eduard-Constantin

Companion script for `MPC_SS_vs_IO_presentation.pptx`. The same text is in each slide's speaker notes (PowerPoint › Presenter View).

**Estimated speaking time: 8:55** (about 130 words per minute, plus a few seconds per slide change), plus questions. Main talk; the detailed technical deck and its script are MPC_SS_vs_IO_presentation_detailed.pptx / MPC_presentation_speech_detailed.md.

| Slides | Speaker | Time |
|---|---|---|
| 1–6 | Minea Eduard-Constantin | 4:28 |
| 7–12 | Gavril Emil-Constantin | 3:43 |
| 13 | Minea Eduard-Constantin | 0:30 |
| 14 | Minea Eduard-Constantin and Gavril Emil-Constantin | 0:14 |

Totals: Minea Eduard-Constantin 4:58 · Gavril Emil-Constantin 3:43 · Minea Eduard-Constantin and Gavril Emil-Constantin 0:14

Delivery tips: numbers are already rounded the way they should be said; pause briefly at each hand-over line; on chart slides, point to the curve as its colour is named.

---

## Slide 1 – Title

*Minea Eduard-Constantin · ~24 s · starts at 0:00*

Good morning. We are Minea Eduard-Constantin and Gavril Emil-Constantin. Our work is about predictive control: we built two kinds of predictive controllers, for two different machines, and compared them. The question we want to answer is simple – which one should you use, and when?

## Slide 2 – Predictive control in one picture

*Minea Eduard-Constantin · ~43 s · starts at 0:24*

First, what is predictive control? It works like a good driver. The controller has a model of the machine, so it can predict how the machine will respond in the next moments. Using that prediction, it plans the best sequence of commands – reach the target, but without overusing the actuator. Then it applies only the first command, measures again, and re-plans. This happens every ten to twenty milliseconds.

The only real difference between the methods we compare is which model they use to look ahead.

## Slide 3 – Two ways to look ahead

*Minea Eduard-Constantin · ~64 s · starts at 1:07*

There are two ways to build that model.

The state-space approach has an inside view: it tracks the internal quantities of the machine, like current, speeds or the twist of a shaft. Its big advantage is that it can plan directly with the physical limits – the version that solves an optimisation at every step, called QP, guarantees them. The downside: it needs all those internal quantities, and it hits the target exactly only if the model is exact.

The second approach is GPC – Generalized Predictive Control. It has an outside view: it only uses the history of commands and measured outputs. It has built-in integral action, so it never keeps a lasting error, and it produces smooth commands. But in its standard form it does not know about the limits.

## Slide 4 – Two test machines

*Minea Eduard-Constantin · ~51 s · starts at 2:11*

We tested both on two machines.

In the lab, a DC motor: we command the voltage, we control the speed, and the voltage is limited to fifteen volts. It is very fast and easy to move – which tempts a controller to ask for far more voltage than exists.

In the project, a vehicle drivetrain: we command the engine torque and control the wheel speed, with the engine limited to one hundred twenty newton-metres. This one is harder: the shaft is springy and oscillates, the car is heavy and slow, and just holding fifty radians per second already needs one hundred fourteen newton-metres.

## Slide 5 – What we found, in one slide

*Minea Eduard-Constantin · ~41 s · starts at 3:02*

Here are our four findings.

One: limits must be built in. Without them, the motor controller asks for two hundred volts where only fifteen exist.

Two: GPC shrugs off disturbances – it always returns exactly to the target.

Three: with the same look-ahead, both methods are similarly fast – about two seconds on the drivetrain.

Four: guarantees cost computation – the QP is about a thousand times slower, but still fast enough.

Let me show you the evidence, starting with the motor.

## Slide 6 – DC motor: without limits, it asks for 200 V

*Minea Eduard-Constantin · ~45 s · starts at 3:43*

Here the motor must go to one hundred, then two hundred radians per second.

The unconstrained state-space controller, in teal, is the fastest – but it needs two hundred volts, which doesn't even fit on the right-hand chart. GPC, in orange, is gentler but still needs forty. Both versions that respect the limit – the QP in dark blue and GPC with clipping in yellow – stay inside fifteen volts and still reach the target in about a fifth of a second.

Gavril will now take you to the drivetrain.

## Slide 7 – Drivetrain: the right tuning makes all the difference

*Gavril Emil-Constantin · ~36 s · starts at 4:28*

Thank you. On the drivetrain we first learned a lesson about tuning.

Our original settings, in purple, focused only on the twist of the shaft. The controller barely reacted, and after fifteen seconds the car still was not at the target speed. Once we told the controller to care about the wheel speed, and to look one second ahead, the same method, in teal, reached the target in under two seconds.

## Slide 8 – Drivetrain: same look-ahead, similar speed

*Gavril Emil-Constantin · ~35 s · starts at 5:04*

Now both methods with the same one-second look-ahead.

State-space MPC reaches the target in one point eight seconds, GPC in two point four, with a small overshoot. The difference is in how they use the engine: state-space MPC starts with a sharp spike of seven hundred newton-metres, while GPC raises the torque smoothly. But both are far above the one-hundred-twenty limit, so on this machine, limits are not optional.

## Slide 9 – With the real engine limit

*Gavril Emil-Constantin · ~38 s · starts at 5:39*

So we applied the real engine limit.

Now the QP version and GPC with clipping behave almost the same. Both need about nine seconds to reach fifty radians per second – and that is not the controller's fault: holding that speed already takes one hundred fourteen of the one hundred twenty newton-metres, so there is very little left to accelerate. The QP has no overshoot and, more importantly, a guarantee; clipping just cuts the command.

## Slide 10 – Disturbances

*Gavril Emil-Constantin · ~39 s · starts at 6:17*

This is the clearest difference between the two methods. We suddenly took away one volt from the motor, and ten newton-metres from the engine.

GPC, in orange, dips and comes back exactly to the target. State-space MPC, in teal, settles slightly below – about half a radian per second, on both machines. That is because GPC has integral action built in: it keeps correcting until the error is zero. We saw the same when the model parameters were wrong.

## Slide 11 – Smoothness and computing cost

*Gavril Emil-Constantin · ~44 s · starts at 6:56*

Two practical aspects.

On the left, the biggest torque jump in one step – note the logarithmic scale. GPC is by far the smoothest, because it penalises changes in torque. The project also asks for a maximum change of two and a half newton-metres per step, which no controller meets yet – that is on our list.

On the right, computing time. The simple laws take about a microsecond; the QP takes about two milliseconds. That is a thousand times more, but still well within the ten-millisecond step.

## Slide 12 – Scorecard

*Gavril Emil-Constantin · ~31 s · starts at 7:40*

Putting it all together.

All three are fast. Only the QP version guarantees the actuator limit. Only GPC has zero lasting error, gives the smoothest commands and needs only the measured output.

So the bottom line: performance is similar. Choose state-space MPC with QP when the limits must be guaranteed; choose GPC when robustness and simplicity matter most. Minea will conclude.

## Slide 13 – Conclusions and next steps

*Minea Eduard-Constantin · ~30 s · starts at 8:11*

To conclude: we built both methods from scratch and checked them against the course results. We learned that limits matter, that tuning matters, and that there is no universal winner.

Next, we want to give the state-space controller integral action, add the torque-change limit, teach GPC about the limits, and estimate the internal states from the speed alone.

## Slide 14 – Thank you

*Minea Eduard-Constantin and Gavril Emil-Constantin · ~14 s · starts at 8:41*

Thank you for your attention. We are happy to take your questions – and we have a backup deck with all the technical details.

---

## Likely questions (for rehearsal)

**Q1. Why does SS-MPC have an offset but GPC does not?**

SS-MPC steers to a target (x∞, u∞) computed from the nominal model; a disturbance or model error moves the true equilibrium, so the target is wrong. GPC's D = 1 − z⁻¹ puts an integrator in the loop: in steady state S(1)·y = T(1)·w with S(1) = T(1), so y = w regardless of the disturbance.

**Q2. Why did you re-tune the drivetrain SS-MPC?**

The stored weights (Q = P = diag(0, 0, 10⁻³), R = 0.2) give a gain of about 10⁻⁶, so the loop was effectively open. Weighting the wheel speed (100) with a 1 s horizon gives a fair comparison with GPC, which also predicts 1 s ahead.

**Q3. Why did you use 0–120 N·m instead of ±80 N·m?**

0–120 N·m is the range given in the project theme. With ±80 N·m the 50 rad/s set-point needs 113.6 N·m in steady state, which is infeasible; we show both.

**Q4. Is clipping GPC as good as a QP?**

On these plants the results are close, because the limit is active mostly in one direction. Clipping gives no guarantee, though: the controller does not know about the limit and can wind up. The QP plans with the limit over the whole horizon.

**Q5. Why doesn't any controller respect |ΔTe| ≤ 2.5 N·m?**

That constraint is not encoded yet. It needs Δu rows in the QP (or a constrained GPC). It is our main open item.

**Q6. Why does GPC settling grow with hp?**

Our implementation feeds the current set-point as w(t + hp) without preview, so a step enters gradually through T(z⁻¹). With a known future reference the lag would disappear.

**Q7. Are the computation times realistic?**

They are MATLAB wall-clock averages, so only indicative. The ratio (about 1000× between QP and explicit laws) is the meaningful part, and all are below the sampling period.

**Q8. How did you validate the implementations?**

Discrete SS and TF step responses agree to ~10⁻¹³; each Diophantine solution is checked against its identity (residual < 10⁻⁸); the lab GPC case reproduces the course validation figure; with no active constraint the QP reproduces the unconstrained law.
