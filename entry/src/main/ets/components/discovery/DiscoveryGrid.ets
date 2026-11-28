import { RESPONSIVE_BREAKPOINT_LARGE, RESPONSIVE_BREAKPOINT_MEDIUM } from '../../config/constants';

@Builder
function emptyGrid(): void {}

@Component
export struct DiscoveryGrid {
    @BuilderParam content: () => void = emptyGrid;

    build() {
        GridRow({
            columns: { xs: 1, sm: 2, md: 3, lg: 3, xl: 3, xxl: 3 },
            gutter: { x: 12, y: 12 },
            breakpoints: { value: [RESPONSIVE_BREAKPOINT_MEDIUM, RESPONSIVE_BREAKPOINT_LARGE],
                reference: BreakpointsReference.WindowSize },
        }) {
            this.content()
        }.width('100%')
    }
}
