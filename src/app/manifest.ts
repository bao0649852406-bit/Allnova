import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "ALLNOVA", short_name: "ALLNOVA", description: "Knowledge Without Boundaries.",
    start_url: "/th", display: "standalone", background_color: "#f8fafc", theme_color: "#0b1b3a",
    icons: [{ src: "/icon.svg", sizes: "any", type: "image/svg+xml" }],
  };
}
