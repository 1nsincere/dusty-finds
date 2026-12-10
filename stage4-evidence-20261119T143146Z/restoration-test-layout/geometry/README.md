# Restoration bench geometry

Isolated Studio presentation harness in place 113871213495650. Controller disk SHA-256 `13DD0DE82058B261F71E9E4B83E8591897828C0DFBED9556578F9D34CF439387`. The five-chip presentation used the installed bench camera, step-specific model poses and real minigame adapters with local callbacks. Screenshots use the emulator’s display scale. All measurements below are logical viewport pixels.

Each row lists the four controls’ minimum gaps to any measured rectangle in the order **hint / progress / chips / Exit**. Each named intersection has a 0 px gap. The [measurements](../measurements.json) give the intersection coordinates and the gap for every pair, including disjoint pairs. The full-model rectangle includes space between the body and loose parts. Rust regions during Test are inactive. Geometric overlap alone does not establish that a touch fails.

| Screenshot | Minimum gaps (px) | All intersecting control–region pairs |
|---|---|---|
| [640x381 AlarmClock Test](./640x381-AlarmClock-Test.jpg) | 0.00 / 0.00 / 0.00 / 118.29 | **Hint** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**Progress** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**StepChips** `RustSpots/Rust1`, `RustSpots/Rust3`, `ItemBody`, `ItemModel` |
| [640x381 ToyCar Wipe](./640x381-ToyCar-Wipe.jpg) | 0.00 / 0.00 / 0.00 / 171.30 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [640x381 AlarmClock Scrape](./640x381-AlarmClock-Scrape.jpg) | 0.00 / 27.34 / 3.34 / 118.29 | **Hint** `ItemModel` |
| [640x381 ToyCar Reassemble](./640x381-ToyCar-Reassemble.jpg) | 0.00 / 0.00 / 0.00 / 171.30 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [640x381 AlarmClock Reassemble](./640x381-AlarmClock-Reassemble.jpg) | 0.00 / 27.34 / 3.34 / 118.29 | **Hint** `ItemModel` |
| [640x381 ToyCar Polish](./640x381-ToyCar-Polish.jpg) | 40.73 / 70.72 / 46.73 / 179.49 | None |
| [750x381 AlarmClock Test](./750x381-AlarmClock-Test.jpg) | 0.00 / 0.00 / 0.00 / 167.32 | **Hint** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**Progress** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**StepChips** `RustSpots/Rust1`, `RustSpots/Rust3`, `ItemBody`, `ItemModel` |
| [750x381 ToyCar Wipe](./750x381-ToyCar-Wipe.jpg) | 0.00 / 0.00 / 0.00 / 223.11 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [750x381 AlarmClock Scrape](./750x381-AlarmClock-Scrape.jpg) | 0.00 / 29.40 / 5.40 / 167.32 | **Hint** `ItemModel` |
| [750x381 ToyCar Reassemble](./750x381-ToyCar-Reassemble.jpg) | 0.00 / 0.00 / 0.00 / 223.11 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [750x381 AlarmClock Reassemble](./750x381-AlarmClock-Reassemble.jpg) | 0.00 / 29.40 / 5.40 / 167.32 | **Hint** `ItemModel` |
| [750x381 ToyCar Polish](./750x381-ToyCar-Polish.jpg) | 45.07 / 75.07 / 51.07 / 231.73 | None |
| [1280x720 AlarmClock Test](./1280x720-AlarmClock-Test.jpg) | 0.00 / 0.00 / 0.00 / 337.11 | **Hint** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**Progress** `RustSpots/Rust1`, `ItemBody`, `ItemModel`<br>**StepChips** `RustSpots/Rust1`, `ItemBody`, `ItemModel` |
| [1280x720 ToyCar Wipe](./1280x720-ToyCar-Wipe.jpg) | 0.00 / 0.00 / 0.00 / 449.85 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [1280x720 AlarmClock Scrape](./1280x720-AlarmClock-Scrape.jpg) | 32.34 / 62.34 / 38.34 / 337.11 | None |
| [1280x720 ToyCar Reassemble](./1280x720-ToyCar-Reassemble.jpg) | 0.00 / 0.00 / 0.00 / 449.85 | **Hint** `ItemModel`, `LooseParts/Wheel2`<br>**Progress** `ItemModel`, `LooseParts/Wheel2`<br>**StepChips** `LooseParts/Wheel1`, `ItemModel` |
| [1280x720 AlarmClock Reassemble](./1280x720-AlarmClock-Reassemble.jpg) | 32.34 / 62.34 / 38.34 / 337.11 | None |
| [1280x720 ToyCar Polish](./1280x720-ToyCar-Polish.jpg) | 114.33 / 144.33 / 120.33 / 464.91 | None |
