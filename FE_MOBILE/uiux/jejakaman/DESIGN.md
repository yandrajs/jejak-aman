---
name: JejakAman
colors:
  surface: '#f9f9ff'
  surface-dim: '#d1daf4'
  surface-bright: '#f9f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f1f3ff'
  surface-container: '#e9edff'
  surface-container-high: '#e1e8ff'
  surface-container-highest: '#d9e2fc'
  on-surface: '#121b2e'
  on-surface-variant: '#404941'
  inverse-surface: '#273044'
  inverse-on-surface: '#edf0ff'
  outline: '#717970'
  outline-variant: '#c0c9be'
  surface-tint: '#2e6a41'
  primary: '#003b1b'
  on-primary: '#ffffff'
  primary-container: '#14532d'
  on-primary-container: '#87c695'
  inverse-primary: '#96d5a3'
  secondary: '#006e2d'
  on-secondary: '#ffffff'
  secondary-container: '#7cf994'
  on-secondary-container: '#007230'
  tertiary: '#572200'
  on-tertiary: '#ffffff'
  tertiary-container: '#7a3300'
  on-tertiary-container: '#ffa06c'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#b1f2be'
  primary-fixed-dim: '#96d5a3'
  on-primary-fixed: '#00210d'
  on-primary-fixed-variant: '#12512c'
  secondary-fixed: '#7ffc97'
  secondary-fixed-dim: '#62df7d'
  on-secondary-fixed: '#002109'
  on-secondary-fixed-variant: '#005320'
  tertiary-fixed: '#ffdbca'
  tertiary-fixed-dim: '#ffb690'
  on-tertiary-fixed: '#341100'
  on-tertiary-fixed-variant: '#783200'
  background: '#f9f9ff'
  on-background: '#121b2e'
  surface-variant: '#d9e2fc'
typography:
  headline-xl:
    fontFamily: Inter
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 48px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Inter
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  body-lg:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  body-md:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  label-lg:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
  headline-lg-mobile:
    fontFamily: Inter
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  base: 8px
  touch-target-min: 48px
  margin-mobile: 20px
  margin-desktop: 40px
  gutter: 16px
  stack-sm: 12px
  stack-md: 24px
  stack-lg: 40px
---

## Brand & Style
The design system is engineered for resilience, safety, and unwavering reliability. It serves hikers and outdoor enthusiasts navigating Indonesian terrain where connectivity is often absent. The visual identity balances the rugged nature of the outdoors with the precision of a professional safety tool.

**Design Style: Modern Functionalism**
- **Clarity First:** A clean, utilitarian aesthetic that prioritizes information density and legibility over decorative elements.
- **Trustworthy:** Uses deep forest greens and structured layouts to evoke a sense of professional authority and environmental harmony.
- **Urgency-Aware:** Employs a semantic hierarchy where color is reserved for critical status communication, ensuring warnings are never missed.
- **Outdoor Optimized:** High-contrast interfaces designed for high-glare environments and one-handed operation.

## Colors
The palette is rooted in a "Safety-First" philosophy. Forest greens dominate the brand experience to ground the app in its natural context, while high-visibility orange and red are strictly reserved for state-based communication.

- **Primary Forest Green (#14532D):** Used for headers, primary actions, and brand identification. It conveys stability.
- **Safety Orange (#F97316):** Used for non-critical alerts, path deviations, or weather advisories.
- **Emergency Red (#DC2626):** Exclusive to SOS triggers and critical life-safety failures.
- **Surface Strategy:** A clean white and off-white background system ensures maximum contrast for text and iconography.

## Typography
This design system utilizes **Inter** for its exceptional legibility and neutral, professional character. The type scale is intentionally enlarged to account for varying light conditions and the physical instability of checking a device while hiking.

- **Headlines:** Bold and tight-lettered for immediate recognition of location or status.
- **Body:** Generous line heights to prevent eye fatigue during long reading sessions (e.g., first aid instructions).
- **Labels:** Used for metadata like coordinates, altitude, and timestamps. These are often semi-bold to maintain clarity at smaller sizes.

## Layout & Spacing
The layout follows a **Fluid Grid** model optimized for mobile-first outdoor use. 

- **Grid:** A 4-column grid for mobile and 12-column for tablet/desktop. 
- **Touch Priority:** Every interactive element adheres to a minimum 48x48px touch target to accommodate gloved hands or shaky movements.
- **Vertical Rhythm:** A strict 8px baseline grid ensures consistent alignment. Larger vertical gaps (stack-lg) are used to separate distinct safety modules (e.g., Map vs. Vital Signs).
- **Safe Zones:** Generous margins (20px+) prevent content from being obscured by rugged phone cases or thumbs.

## Elevation & Depth
To maintain a professional and "flat-functional" look, this design system avoids heavy shadows and skeuomorphism. 

- **Tonal Layering:** Depth is communicated through color value. The background uses a slight off-white (#F8FAFC), while active "cards" use pure white (#FFFFFF).
- **Low-Contrast Outlines:** Elements are defined by 1px borders in a muted gray (#E2E8F0) rather than drop shadows. 
- **State Elevation:** Only the primary "Emergency SOS" or "Active Tracking" buttons may use a subtle, highly diffused ambient shadow to signify they sit at the top of the interaction hierarchy.

## Shapes
The shape language is "Approachable Strength." While corners are rounded to feel modern and ergonomic, the radius is kept disciplined to maintain a sense of structural integrity.

- **Base Radius (8px):** Standard for input fields and small buttons.
- **Large Radius (16px):** Used for primary content cards and containers.
- **Extra Large (24px):** Used for persistent bottom sheets or large status panels.
- **Pill:** Reserved exclusively for status tags (e.g., "GPS FIXED", "OFFLINE MODE") to distinguish them from actionable buttons.

## Components
Consistent component behavior is vital for speed of use in stressful situations.

- **Buttons:** Primary buttons use Forest Green with white text. SOS buttons use Emergency Red with high-contrast white text. All buttons must have a height of at least 52px.
- **Status Indicators:** Large, circular "Safe/Warning/Critical" indicators must appear at the top of the dashboard. They combine color and iconography (Check, Alert, X) for accessibility.
- **Cards:** Used to group location data. They feature 1px borders and 16px internal padding.
- **Input Fields:** Large, clear labels with a focused state border of 2px Forest Green. No placeholder text should replace a permanent label.
- **Chips:** Used for quick-filter trail types or terrain. These use the Light Green (#DCFCE7) background with Primary Green text for high legibility.
- **Progress Bars:** Used for battery life and signal strength, utilizing semantic colors (Green for >20%, Orange for <20%, Red for <5%).