/* Configuration Tailwind du site KAYZEN Flux : copie de celle de www.kayzen-lyon.com
 * (kayzen-cf/tailwind.config.ts), pour que les classes de l'enveloppe donnent
 * exactement les mêmes règles. Seuls changent « content » (les pages de ce site)
 * et le chargement des deux extensions, résolues dans le dépôt de www.
 * Générer la feuille : node scripts/generer-css.mjs (voir ce fichier). */
const path = require("node:path");
const modules = path.join(process.env.KAYZEN_CF || "D:/1x/kayzen-elevate-spark-main24042026/kayzen-cf", "node_modules");
const tailwindcssAnimate = require(path.join(modules, "tailwindcss-animate"));
const typography = require(path.join(modules, "@tailwindcss/typography"));

module.exports = {
  darkMode: ["class"],
  content: [path.join(__dirname, "..", "public", "*.html"), path.join(__dirname, "..", "public", "assets", "site.js")],
  prefix: "",
  theme: {
    container: {
      center: true,
      /* Gouttière progressive : 1rem au mobile (et non 2rem, qui étranglait
         le contenu sur 360px), 2rem à partir de la tablette. */
      padding: {
        DEFAULT: "1rem",
        sm: "1.5rem",
        lg: "2rem",
      },
      screens: {
        "2xl": "1400px",
      },
    },
    extend: {
      fontFamily: {
        /* Une seule police display : Outfit. Nunito a été retirée
           (3e famille chargée pour 2 graisses → 2 requêtes CSS + FOUT). */
        /* Replis calibrés : voir « Polices de repli » dans src/index.css. */
        display: ["Outfit", "Outfit Fallback", "system-ui", "sans-serif"],
        body: ["Plus Jakarta Sans", "Plus Jakarta Sans Fallback", "system-ui", "sans-serif"],
      },
      colors: {
        border: "hsl(var(--border))",
        "border-strong": "hsl(var(--border-strong))",
        input: "hsl(var(--input))",
        ring: "hsl(var(--ring))",
        background: "hsl(var(--background))",
        foreground: "hsl(var(--foreground))",
        primary: {
          DEFAULT: "hsl(var(--primary))",
          foreground: "hsl(var(--primary-foreground))",
        },
        secondary: {
          DEFAULT: "hsl(var(--secondary))",
          foreground: "hsl(var(--secondary-foreground))",
        },
        destructive: {
          DEFAULT: "hsl(var(--destructive))",
          foreground: "hsl(var(--destructive-foreground))",
        },
        success: "hsl(var(--success))",
        warning: "hsl(var(--warning))",
        muted: {
          DEFAULT: "hsl(var(--muted))",
          foreground: "hsl(var(--muted-foreground))",
        },
        accent: {
          DEFAULT: "hsl(var(--accent))",
          foreground: "hsl(var(--accent-foreground))",
        },
        popover: {
          DEFAULT: "hsl(var(--popover))",
          foreground: "hsl(var(--popover-foreground))",
        },
        card: {
          DEFAULT: "hsl(var(--card))",
          foreground: "hsl(var(--card-foreground))",
        },
        sidebar: {
          DEFAULT: "hsl(var(--sidebar-background))",
          foreground: "hsl(var(--sidebar-foreground))",
          primary: "hsl(var(--sidebar-primary))",
          "primary-foreground": "hsl(var(--sidebar-primary-foreground))",
          accent: "hsl(var(--sidebar-accent))",
          "accent-foreground": "hsl(var(--sidebar-accent-foreground))",
          border: "hsl(var(--sidebar-border))",
          ring: "hsl(var(--sidebar-ring))",
        },
        kayzen: {
          green: "hsl(var(--kayzen-green))",
          glow: "hsl(var(--kayzen-glow))",
        },
        navy: {
          DEFAULT: "hsl(var(--navy))",
          deep: "hsl(var(--navy-deep))",
        },
        "gold-bright": {
          DEFAULT: "hsl(var(--gold-bright))",
        },
        rose: {
          DEFAULT: "hsl(var(--rose))",
        },
        violet: {
          DEFAULT: "hsl(var(--violet))",
        },
        cyan: {
          DEFAULT: "hsl(var(--cyan))",
        },
        gold: {
          DEFAULT: "hsl(var(--gold))",
        },
        indigo: {
          DEFAULT: "hsl(var(--indigo))",
        },
        surface: {
          elevated: "hsl(var(--surface-elevated))",
          glass: "hsl(var(--surface-glass))",
          sunken: "hsl(var(--surface-sunken))",
        },
      },
      borderRadius: {
        lg: "var(--radius)",
        md: "calc(var(--radius) - 2px)",
        sm: "calc(var(--radius) - 4px)",
        "2xl": "1rem",
        "3xl": "1.5rem",
        "4xl": "2rem",
      },
      boxShadow: {
        /* Échelle d'ombres unifiée à 4 niveaux, toutes teintées navy et
           calées sur la même direction de lumière (0 / +Y). Déclarées ici
           pour que hover:/focus: soient réellement générées par Tailwind. */
        e1: "0 1px 2px hsl(214 30% 20% / 0.05)",
        e2: "0 2px 6px hsl(214 30% 20% / 0.06), 0 1px 2px hsl(214 30% 20% / 0.04)",
        e3: "0 8px 20px -6px hsl(214 30% 20% / 0.10), 0 2px 6px hsl(214 30% 20% / 0.05)",
        e4: "0 24px 48px -16px hsl(214 30% 20% / 0.18), 0 4px 12px hsl(214 30% 20% / 0.06)",
        /* Alias historiques — conservés pour ne pas casser les 40+ pages,
           mais réalignés sur l'échelle ci-dessus (fini le halo coloré). */
        glow: "0 8px 20px -6px hsl(214 30% 20% / 0.14), 0 2px 6px hsl(214 30% 20% / 0.06)",
        premium: "0 2px 6px hsl(214 30% 20% / 0.06), 0 1px 2px hsl(214 30% 20% / 0.04)",
      },
      spacing: {
        "header-total": "calc(var(--topbanner-h) + var(--header-h))",
      },
      /* Couleurs de `prose` rabattues sur les tokens : sans cela, le plugin
         peint titres, liens et texte dans ses gris propres (#111827…), hors
         charte et insensibles au thème sombre. `prose-invert` hérite des
         mêmes variables, qui suivent déjà `.dark`. */
      typography: {
        DEFAULT: {
          css: {
            "--tw-prose-body": "hsl(var(--foreground))",
            "--tw-prose-headings": "hsl(var(--navy))",
            "--tw-prose-lead": "hsl(var(--muted-foreground))",
            "--tw-prose-links": "hsl(var(--primary))",
            "--tw-prose-bold": "hsl(var(--foreground))",
            "--tw-prose-counters": "hsl(var(--muted-foreground))",
            "--tw-prose-bullets": "hsl(var(--border-strong))",
            "--tw-prose-hr": "hsl(var(--border))",
            "--tw-prose-quotes": "hsl(var(--foreground))",
            "--tw-prose-quote-borders": "hsl(var(--border-strong))",
            "--tw-prose-captions": "hsl(var(--muted-foreground))",
            "--tw-prose-code": "hsl(var(--foreground))",
            "--tw-prose-pre-code": "hsl(var(--background))",
            "--tw-prose-pre-bg": "hsl(var(--foreground))",
            "--tw-prose-th-borders": "hsl(var(--border-strong))",
            "--tw-prose-td-borders": "hsl(var(--border))",
            "--tw-prose-invert-body": "hsl(var(--foreground))",
            "--tw-prose-invert-headings": "hsl(var(--navy))",
            "--tw-prose-invert-lead": "hsl(var(--muted-foreground))",
            "--tw-prose-invert-links": "hsl(var(--primary))",
            "--tw-prose-invert-bold": "hsl(var(--foreground))",
            "--tw-prose-invert-counters": "hsl(var(--muted-foreground))",
            "--tw-prose-invert-bullets": "hsl(var(--border-strong))",
            "--tw-prose-invert-hr": "hsl(var(--border))",
            "--tw-prose-invert-quotes": "hsl(var(--foreground))",
            "--tw-prose-invert-quote-borders": "hsl(var(--border-strong))",
            "--tw-prose-invert-captions": "hsl(var(--muted-foreground))",
            "--tw-prose-invert-code": "hsl(var(--foreground))",
            "--tw-prose-invert-pre-code": "hsl(var(--background))",
            "--tw-prose-invert-pre-bg": "hsl(var(--card))",
            "--tw-prose-invert-th-borders": "hsl(var(--border-strong))",
            "--tw-prose-invert-td-borders": "hsl(var(--border))",
            maxWidth: "none",
          },
        },
      },
      keyframes: {
        "accordion-down": {
          from: { height: "0" },
          to: { height: "var(--radix-accordion-content-height)" },
        },
        "accordion-up": {
          from: { height: "var(--radix-accordion-content-height)" },
          to: { height: "0" },
        },
      },
      animation: {
        "accordion-down": "accordion-down 0.3s cubic-bezier(0.16, 1, 0.3, 1)",
        "accordion-up": "accordion-up 0.25s cubic-bezier(0.16, 1, 0.3, 1)",
      },
      transitionTimingFunction: {
        apple: "cubic-bezier(0.16, 1, 0.3, 1)",
        /* Courbe « ressort » des petits éléments (léger dépassement). Nommée
           ici : la forme arbitraire `ease-[cubic-bezier(…)]` est ambiguë pour
           Tailwind, qui l'avertissait à chaque build. */
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",
      },
    },
  },
  /* @tailwindcss/typography était installé mais jamais enregistré : les
     classes `prose` du chatbot et des pages légales ne produisaient aucune
     règle CSS (0 sélecteur `.prose` dans le CSS construit). */
  plugins: [tailwindcssAnimate, typography],
};
