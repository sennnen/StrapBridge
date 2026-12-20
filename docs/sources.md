# Where the knowledge came from

All code here was written for this project. Facts about the strap came from its own recordings and from reading other
people's work; none of their code is copied. Their licences would not allow it in most cases.

| Project | Licence | What was learned |
| --- | --- | --- |
| Maverick (this project's predecessor) | Same owner | Message framing, commands, first field map |
| [whoop-mg-client](https://github.com/ribhupanwar/whoop-mg-client) | None stated | Field map checked over 2.8 million records; how rarely blood oxygen is reported |
| [NOOP](https://github.com/ryanbr/noop) | PolyForm Noncommercial | Asking to write wrist temperature crashes an app |
| [OpenStrap edge](https://github.com/OpenStrap/edge) | AGPL-3.0 | Reports of the certificate requirement |

Checked here against an MG on firmware 50.44.1.0: heart rate, second heart rate (correlation 0.99), beat intervals,
gravity, skin temperature. The step field behaves as described but has not been checked against a counted walk.
