import Testing
@testable import Core
@testable import Data
@testable import Navigation

@MainActor
struct RouterTests {
    @Test func pushIncreasesDepth() {
        let router = Router()
        router.push(.itemDetail(.openLibraryWork("a")))
        router.push(.creator(.openLibraryAuthor("b")))
        #expect(router.depth == 2)
    }

    @Test func popOnEmptyStackIsSafe() {
        let router = Router()
        router.pop()
        #expect(router.depth == 0)
    }

    @Test func popToRootClearsStack() {
        let router = Router()
        router.setStack([
            .itemDetail(.openLibraryWork("a")),
            .creator(.openLibraryAuthor("b")),
            .itemDetail(.openLibraryWork("c")),
        ])
        router.popToRoot()
        #expect(router.depth == 0)
    }
}

@MainActor
struct TabCoordinatorTests {
    @Test func reTappingSelectedTabPopsToRoot() {
        let coordinator = TabCoordinator()
        coordinator.select(.search)
        coordinator.router(for: .search).push(.itemDetail(.openLibraryWork("a")))

        coordinator.select(.search)

        #expect(coordinator.router(for: .search).depth == 0)
    }

    @Test func switchingTabsKeepsEachStack() {
        let coordinator = TabCoordinator()
        coordinator.select(.search)
        coordinator.router(for: .search).push(.itemDetail(.openLibraryWork("a")))

        coordinator.select(.library)
        coordinator.select(.search)

        #expect(coordinator.router(for: .search).depth == 1)
    }

    @Test func openingALinkSelectsItsTabAndReplacesOnlyThatStack() {
        let coordinator = TabCoordinator()
        coordinator.router(for: .search).push(.itemDetail(.openLibraryWork("kept")))
        coordinator.router(for: .home).push(.creator(.openLibraryAuthor("replaced")))

        coordinator.open(DeepLink(tab: .home, routes: [.itemDetail(.tmdbFilm(1)), .creator(.tmdbPerson(2))]))

        #expect(coordinator.selectedTab == .home)
        #expect(coordinator.router(for: .home).depth == 2)
        #expect(coordinator.router(for: .search).depth == 1)
    }
}
