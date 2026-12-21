import { Hero } from "@/components/hero";
import { Nav } from "@/components/nav";
import { AiSection, ChallengesSection, DownloadSection, FeaturesSection, Footer, GameplaySection, TeamSection } from "@/components/sections";
import { getRelease } from "@/data/release";

export default function Home() {
  const release = getRelease();
  return (
    <>
      <Nav />
      <main>
        <Hero version={release.version} />
        <DownloadSection {...release} />
        <FeaturesSection />
        <GameplaySection />
        <AiSection />
        <TeamSection />
        <ChallengesSection />
      </main>
      <Footer downloads={release.downloads} />
    </>
  );
}
