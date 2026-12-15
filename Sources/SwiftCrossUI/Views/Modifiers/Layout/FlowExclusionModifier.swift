extension View {
    /// Makes the lines of the ``Flow`` inside this view wrap around an area at
    /// the flow's top leading or top trailing corner.
    ///
    /// Lines of the flow that start above the exclusion's height are made
    /// narrower by the exclusion's width, so that the flow's content can sit
    /// beside a view (such as a figure) placed in that corner. The flow itself
    /// is then as wide as the width proposed to it.
    ///
    /// The exclusion is used by the first flow inside this view that has more
    /// than one child (a ``Flow`` containing a single ``ForEach`` passes it on
    /// to the ``ForEach``). That flow doesn't pass the exclusion on to its
    /// children.
    ///
    /// - Parameter exclusion: The area to wrap around, or `nil` to remove any
    ///   exclusion set by an enclosing view.
    /// - Returns: A view whose flows wrap around `exclusion`.
    public func flowExclusion(_ exclusion: FlowExclusion?) -> some View {
        environment(\.flowExclusion, exclusion)
    }
}
