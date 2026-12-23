# Lesson 3: PWM: a counter and a compare

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-3) (length 06:55), or `videos/u3_pwm.mp4` after `./render.sh`. Subtitles: `videos/u3_pwm.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` On, off, and something in between
* `00:48` A counter and a compare
* `01:19` Choosing the numbers
* `02:20` The glitch, and the shadow register
* `03:17` The design
* `04:32` Getting it to a pin
* `05:08` A fade that looks even
* `05:40` How you know it works
* `06:19` Recap

## On, off, and something in between

**[00:06]** A digital pin knows two things: on and off. So how do you dim an LED, or run a motor at half speed?

**[00:16]** Switch it, fast. This pin is on for a quarter of the time. Your eye cannot follow, and sees an LED at a quarter of its light.

**[00:28]** Make the on time longer, and the light grows. This is pulse width modulation, PWM. The share of the on time is called the duty.

**[00:39]** A motor does the same with its coil, which smooths the current. It feels a part of the voltage.

## A counter and a compare

**[00:49]** How do you build it? You need two things that you have built many times. First, a counter. It counts up to the period, and starts again.

**[01:01]** Second, a comparator. The pin is one while the counter is below duty.

**[01:07]** That is all. One line of logic.

**[01:11]** Raise duty, and the pulse gets wider. Lower it, and the pulse shrinks. The period never changes.

## Choosing the numbers

**[01:20]** The counter runs at fifty megahertz. So the frequency is fifty million divided by period.

**[01:27]** For an LED, one kilohertz is far too fast to see. The period is fifty thousand clocks, so you have fifty thousand steps of brightness.

**[01:38]** A hobby servo wants fifty hertz, and a pulse between one and two milliseconds. That pulse is not a power, it is a message: the angle.

**[01:49]** A motor hums if you switch it at a frequency you can hear, so people use twenty kilohertz. Now there are only twenty-five hundred steps. Speed and resolution pull against each other.

**[02:03]** Your turn. One point five milliseconds is the middle of the servo. Which duty is that, at fifty megahertz?

**[02:15]** Seventy-five thousand. Halfway between fifty and one hundred thousand.

## The glitch, and the shadow register

**[02:21]** There is one trap in this design. What if the program changes duty in the middle of a period?

**[02:30]** Say the counter is at five hundred, and duty was two hundred. The pin already went low. Now the program writes nine hundred.

**[02:40]** Five hundred is below nine hundred, so the pin goes high again. This one period has two pulses. A servo twitches, and a motor bridge may do worse.

**[02:52]** The cure is a shadow register. The program writes duty. The comparator uses a copy, and the copy is loaded only when a period ends.

**[03:03]** The same goes for period itself. If you make it smaller than the counter already is, the counter misses the end and runs through all thirty-two bits. That takes eighty-six seconds.

## The design

**[03:18]** The block sits at address one, zero zero zero, seven, zero zero zero. One period for all, one enable bit per channel, and four duties. Four channels share one counter, and each has its own comparator.

**[03:35]** And here are the lines that matter, with their blanks.

**[03:40]** Last is the final clock of a period. The counter starts at zero. So a period of ten clocks ends at which number? And which period do you compare with, the written one or the shadow?

**[03:57]** At the end of a period, or while everything is off, three things happen together: the counter restarts, and both shadows take their new values.

**[04:08]** And the output: enabled, and the counter below duty. Again, choose carefully which duty.

**[04:15]** Check the two ends yourself. Duty zero is never true, so the pin is always off. Duty equal to period is always true, with no gap. That is why the compare is less than, and not less or equal.

## Getting it to a pin

**[04:33]** The RGB LED already belongs to the GPIO. Two blocks cannot drive one pin. So a channel takes the pin only while it is enabled, and gives it back afterwards.

**[04:46]** Real chips call this the alternate function of a pin. Here, it is one line in the FPGA top.

**[04:55]** If you connect a servo, give it its own five volt supply, and join the grounds. It draws far more current than a board pin may give.

## A fade that looks even

**[05:09]** Now use it. This loop fades the red LED in, in about one second.

**[05:15]** Why i times i, and not simply i? Your eye does not see light in proportion. In the dark it notices tiny steps. In bright light it hardly notices big ones.

**[05:29]** A straight ramp seems to jump up and then stop. Squaring the number is a cheap correction, and you have a hardware multiplier for it.

## How you know it works

**[05:41]** What must the test show?

**[05:44]** Period one thousand, duty two hundred and fifty: the pin is high for exactly two hundred and fifty clocks. In the reference that is five microseconds out of twenty.

**[05:57]** Both ends: no pulse at duty zero, and no gap at full duty.

**[06:03]** A change in the middle of a period shows only in the next one.

**[06:09]** And with the enable off, the GPIO drives the LED as before. Your RGB program must not notice anything.

## Recap

**[06:19]** PWM is a counter, and one comparator per channel.

**[06:23]** Frequency is 50,000,000 / PERIOD, and a longer period gives finer steps.

**[06:29]** A shadow register makes a change wait for the end of the period.

**[06:35]** With a less-than compare, duty 0 is always off, and duty PERIOD always on.

**[06:42]** A pin has one driver: the enable bit chooses between GPIO and PWM.

**[06:48]** In the next lesson: block RAM, 64 kilobytes and no extra stall.
