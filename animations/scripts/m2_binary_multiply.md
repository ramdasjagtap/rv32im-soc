# Lesson 2: Binary multiplication, signed and unsigned

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-2) (length 06:43), or `videos/m2_binary_multiply.mp4` after `./render.sh`. Subtitles: `videos/m2_binary_multiply.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Multiplying by hand
* `00:39` The same in binary
* `01:42` One bit of a partial product is an AND gate
* `02:27` How wide is the product?
* `03:08` Signed numbers: two's complement
* `03:37` The low half does not care
* `04:16` Sign extension fixes the high half
* `04:45` One multiplier for all four
* `05:18` A 32-bit example
* `06:06` Recap

## Multiplying by hand

**[00:05]** Let's start with something you learned in school. Twenty three times fourteen.

**[00:11]** You multiply twenty three by each digit of fourteen, one digit at a time. Times four gives ninety two. Times one gives twenty three, written one place to the left, because that digit is worth ten.

**[00:27]** Those rows are called partial products. Add them up and you have the answer, three hundred twenty two. A hardware multiplier does exactly this, only in binary.

## The same in binary

**[00:40]** Now in binary. Eleven, which is 1011, times thirteen, which is 1101. The first number is the multiplicand, the second is the multiplier.

**[00:50]** The lowest bit of the multiplier is a one. So the first partial product is just the multiplicand: 1011.

**[00:59]** The next bit is a zero. Zero times anything is zero, so this row is all zeros, shifted one place to the left.

**[01:09]** The next bit is one again: another copy of 1011, shifted two places.

**[01:16]** And the top bit is one: a copy shifted three places.

**[01:21]** Add the four rows and you get 10001111. That is one hundred forty three, which is eleven times thirteen. It works.

**[01:31]** Binary makes it much easier than decimal. There is no times table. Every partial product is either zero, or a copy of the multiplicand, shifted.

## One bit of a partial product is an AND gate

**[01:43]** Look at one bit of a partial product. It is bit i of the multiplicand, if bit j of the multiplier is one. Otherwise it is zero.

**[01:55]** One times one is one, anything with a zero is zero. That is exactly an AND gate. So making all partial products is cheap: one AND gate per bit.

**[02:08]** For four bits that is sixteen AND gates. For thirty two bits it is one thousand and twenty four. The hard part is not making the rows. The hard part is adding thirty two rows quickly. Lessons three and four are all about that.

## How wide is the product?

**[02:28]** How many bits does the answer need? Try the biggest four-bit numbers. Fifteen times fifteen is two hundred twenty five, which needs eight bits.

**[02:38]** In general, n bits times n bits gives two n bits. Your registers are thirty two bits, so the full product is sixty four bits, and it does not fit in one register.

**[02:53]** That is why RISC-V splits it. mul writes the low thirty two bits. The mulh instructions write the high thirty two bits. A program that needs all sixty four bits simply does both.

## Signed numbers: two's complement

**[03:08]** Now signed numbers. Your CPU uses two's complement. The bits are the same, only the meaning of the top bit changes.

**[03:18]** Unsigned, 1111 is eight plus four plus two plus one, fifteen. Signed, the top bit is worth minus eight instead of plus eight, so 1111 is minus one.

**[03:30]** So the same bits can be fifteen or minus one. Does the multiplier care?

## The low half does not care

**[03:38]** Try it. Take 1111 times 0011. Unsigned, that is fifteen times three, forty five. Signed, it is minus one times three, minus three.

**[03:48]** Look at the low four bits: 1101 in both cases. The low half of a product is the same whether you call the numbers signed or unsigned.

**[04:00]** The high half is different: 0010 unsigned, 1111 signed. So one mul instruction is enough for the low half, but the high half needs to know the signs. That is why there are three mulh instructions.

## Sign extension fixes the high half

**[04:17]** Here is the trick that fixes it. Before multiplying, make both numbers twice as wide. A signed number is extended by copying its sign bit. An unsigned number is extended with zeros. Neither changes the value.

**[04:32]** Then multiply them like unsigned numbers and keep the low two n bits. The answer is the correct product, signed or unsigned, because the low half never cares.

## One multiplier for all four

**[04:46]** So the four multiply instructions differ only in how each operand is extended, and which half is kept.

**[04:54]** A neat consequence: you do not need four multipliers. Add just one extra bit on the left of each operand, the sign bit or a zero, and use one signed thirty three by thirty three bit multiplier. Bits thirty one to zero give mul, bits sixty three to thirty two give the mulh family.

## A 32-bit example

**[05:18]** One last example with real thirty two bit values. rs1 is all ones and rs2 is two.

**[05:26]** mul gives the low half, all ones except the last bit, the same for every sign.

**[05:33]** For mulh, rs1 is minus one, and minus one times two is minus two. The sixty four bit minus two has a high half of all ones. mulhsu gives the same here, because rs2 is positive either way.

**[05:50]** For mulhu, rs1 is about four billion. Times two needs thirty three bits, so the high half is just one. Same bits in, three different answers. The tests in lesson eight use cases exactly like these.

## Recap

**[06:07]** Partial products: each row is 0 or a shifted copy of the multiplicand.

**[06:13]** One partial-product bit = an AND gate; the hard part is adding the rows.

**[06:19]** n × n bits = 2n bits: mul keeps the low half, mulh* the high half.

**[06:27]** The low half is the same for signed and unsigned operands.

**[06:32]** Sign- or zero-extend to 33 bits: one signed multiplier does all four.

**[06:38]** In the next lesson: Shift-and-add and array multipliers.
