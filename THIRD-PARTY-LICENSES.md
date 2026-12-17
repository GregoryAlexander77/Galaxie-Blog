# Third-Party Licenses

Galaxie Blog is released under the Apache License 2.0 (see `LICENSE`). It also includes the third-party libraries listed below, each under its own license. Those licenses apply to the bundled copies of the libraries, not to the rest of Galaxie Blog.

This file is a summary, not legal advice. The license text that ships with each library controls.

## Libraries that restrict commercial use

None. FancyBox 2, which previously restricted commercial use, has been replaced with GLightbox (see below).

## Libraries and their licenses

| Library | Used for | License | Notes |
|---|---|---|---|
| Kendo UI Core (`assets/libs/kendoCore`) | Widgets, grids, windows | Free, open-source Kendo UI bundle | The commercial Kendo UI product is not included. |
| GLightbox 3.3.1 (`assets/libs/glightbox`) | Enlarged view for galleries and images | MIT | License file included in the folder. |
| TinyMCE 5.10.9 (`assets/libs/tinymce`) | Post editor | LGPL 2.1 | Galaxie Blog's changes are listed in `assets/libs/tinymce/GALAXIE-PATCHES.txt`. |
| GreenSock TweenMax and ScrollToPlugin (`assets/libs/greenSock`) | Animation | GreenSock "standard no charge" license | Club plugins, which are sold separately, are not used. |
| Swiper (`assets/libs/swiper`) | Carousels | MIT | |
| Plyr (`assets/libs/plyr`) | Video player | MIT | |
| three.js (`assets/libs/three`) | Animated backgrounds | MIT | |
| Vanta.js (`assets/libs/vanta`) | Animated backgrounds | MIT | |
| Uppy (`assets/libs/uppy`) | Image and video uploads | MIT | |
| Day.js (`assets/libs/dayjs`) | Dates | MIT | |
| Grapick (`assets/libs/grapick`) | Gradient editor | MIT | |
| Pickr (`assets/libs/pickr`) | Color picker | MIT | |
| jsGrid (`assets/libs/jsGrid`) | Grids | MIT | |
| ScrollMagic (`assets/libs/scrollMagic`) | Scroll effects | MIT | License file included in the folder. |
| Prism (`assets/libs/prism`) | Code highlighting | MIT (code); CC0 or MIT (themes) | License files included in the folder. |
| CodeMirror 5 (`assets/libs/codemirror5`) | Code editing | MIT | License file included in the folder. |
| get-video-id (`assets/libs/get-video-id`) | Video links | MIT | License file included in the folder. |
| like-dislike (`assets/libs/likeDislike`) | Reaction buttons | MIT | License file included in the folder. |
| p5.js (`assets/libs/p5`) | Included library | LGPL 2.1 | |
| qrcode-generator 1.4.4 (`assets/libs/qrcode-generator`) | The QR code for two-step sign-in | MIT | License in the header of `qrcode.js`. |
| Chart.js 4.6.3 and chartjs-plugin-zoom 3.0.2 (`assets/libs/chartjs`) | The Statistics window's charts when Kendo UI Professional isn't used | MIT | License files included in the folder. |

## Pictures

The sample logos of the Site Wizard and the theme backgrounds were made for Galaxie Blog with AI. They are free to use, and come under the same Apache License 2.0 as Galaxie Blog.

## Services

| Service | Used for | Terms |
|---|---|---|
| Azure Maps | Maps and routes | Microsoft's terms apply. Each site supplies its own key, and usage is billed to that account. |

## Notes for maintainers

- Several libraries do not include a license file in this repository. Their licenses above are taken from each project's public license. Add the license file to each library's folder before release.
- Keep this file in step with the "Software and Licenses" page in the Galaxie Blog docs.
