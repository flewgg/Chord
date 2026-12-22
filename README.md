# Chord

<img src=".github/Chord.webp" width="640" alt="A white see-through case with a circuit board inside, a dot matrix display that says Grape, and three purple keys. The left one is lit.">

A little see-through gadget for the Mac desktop, in the colours of the iMac G3. The keys go down, light up and change the
colour, and that is all it does.

It is drawn with Metal and loads no images and no 3D models, everything is computed in the shaders. The icon is rendered with
them too.

To try it, open `Chord.xcodeproj` in Xcode and run it. It needs macOS 14 or later.

> [!WARNING]
> This is an experiment, not a maintained project. It has only been tested on my own Mac, so expect rough edges.

## Plastic

The white case and the coloured keys are one material: clear plastic with some milk and some dye in it. They only differ in
how thick they are, how milky, and what colour. What is behind it gets bent, blurred and tinted by the plastic in the way,
much like Liquid Glass does with what is behind a window. The whole material is in
[Plastic.h](Chord/Renderer/Plastic.h), and the slider for clearness changes how much milk is in it.

<img src=".github/Clearness.webp" width="840" alt="The same blue gadget three times: in solid white, frosted and clear plastic.">

### Dye

Every bit of the way through the plastic takes the same share of the light, which is the Beer-Lambert law. So a key is
darker at its edges, where it is thicker. T is what is left after a depth of d₀.

$$T(d) = T^{d / d_0}$$

### Milk

Milk scatters light instead of absorbing it. The deeper the plastic, the less gets through from below, and the more comes
back from above in the colour of the dye. L is the light on it.

$$C = T(d) e^{-d / s} C_{behind} + T (1 - e^{-d / s}) L$$

It blurs what is behind it as well, and more so the further it is away.

$$\sigma \propto \frac{d}{\sqrt{s}}$$

### Refraction

Light bends on its way in, by Snell's law. The top is flat and shows things where they are. The slopes and the rounded
edges move them to the side, like the edge of a lens.

$$\sin\theta = n \sin\theta_t$$

### Reflection

Something clear is easy to miss. What gives it away is the lamp it mirrors, which lies on top of everything below and ends
where the plastic does. How much it mirrors depends on the angle, by Schlick's approximation of Fresnel.

$$F = F_0 + (1 - F_0)(1 - \cos\theta)^5$$

## Light

### Spherical Gaussians

Every light in the room is one. How much of it a rough surface reflects can be written down directly, so nothing is sampled
and there is no noise.

$$L(v) = a e^{\lambda (v \cdot \mu - 1)}$$

### Adding up

Light from two lamps is the sum of the light from each. So the block is drawn once in the light of the room, and once in
that of the LEDs. After that only the keys that move are drawn again, and the rest is added up.

$$L = L_{room} + g L_{LEDs}$$

### Glare

Light scatters in an eye or a lens, and fades with the square of the distance. This is the glow around a pressed key.

$$g(d) = \frac{1}{(1 + d / r)^2}$$

## Keys

A key is a mass on a spring with 1 mm of travel. It is stiffer on the way down than on the way up.

$$\ddot{x} = k(x_0 - x) - c\dot{x}$$

The symbols on them are SF Symbols, traced into a distance field, so they can stand out of the plastic and catch the light.
The display has 111 by 25 dots behind black glass, and its letters are plain text in [DotFont.swift](Chord/Deck/DotFont.swift).

## Board

What you see through the plastic is a complete circuit. The parts are real ones, drawn from their datasheets, and everything
is wired up in [Board.json](Chord/Board/Board.json). It has never been built, so I can't say that it works.

## References

Apple's patents on keyboards:

- [Keycaps with reduced thickness](https://patents.google.com/patent/US10002727B2/en)
- [Legend highlighting](https://patents.google.com/patent/US9041563B2/en)
- [Uniform illumination of keys](https://patents.google.com/patent/US9997304B2/en)
- [Backlit keyboard including reflective component](https://patents.google.com/patent/US9704665B2/en)

## License

MIT
