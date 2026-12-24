import AppKit

struct ModuleStackMembership: Codable, Equatable {
    let id: UUID
    var order: Int
    var selected: Bool
    var frame: CGRect
    var locked: Bool
}

struct ModuleStackTab: Equatable {
    let id: UUID
    let name: String
    let selected: Bool
    let color: ModuleBackground.Color?
    let theme: ModuleTheme?
    var symbol: String? = nil
    var image: Data? = nil
}

enum ModuleStacks {
    static let tabHeight: CGFloat = 40
    static func members(_ id: UUID, in modules: [DesktopModule]) -> [Int] {
        modules.indices.filter { modules[$0].stack?.id == id }.sorted {
            let left = modules[$0].stack!.order
            let right = modules[$1].stack!.order
            return left == right ? $0 < $1 : left < right
        }
    }

    static func normalize(_ modules: inout [DesktopModule]) {
        for index in modules.indices where modules[index].kind == .dynamicIsland {
            modules[index].stack = nil
        }
        for id in Set(modules.compactMap { $0.stack?.id }) {
            let indices = members(id, in: modules)
            if indices.count == 1, let remaining = indices.first {
                var frame = modules[remaining].stack!.frame
                frame.size.height = max(160, frame.height - tabHeight)
                modules[remaining].frame = frame
                modules[remaining].stack = nil
                continue
            }
            let selected = indices.first { modules[$0].stack?.selected == true } ?? indices[0]
            let placement = modules[selected].stack!
            for (order, index) in indices.enumerated() {
                modules[index].stack = ModuleStackMembership(id: id, order: order, selected: index == selected,
                    frame: placement.frame, locked: placement.locked)
            }
        }
    }

    static func attach(_ guest: UUID, to host: UUID, in modules: inout [DesktopModule]) -> Bool {
        guard guest != host, let base = modules.firstIndex(where: { $0.id == host }),
              let added = modules.firstIndex(where: { $0.id == guest }),
              modules[base].kind == nil, modules[added].kind == nil, modules[added].stack == nil else { return false }
        var frame = modules[base].frame
        frame.size.height += tabHeight
        let stack = modules[base].stack ?? ModuleStackMembership(id: UUID(), order: 0, selected: true,
            frame: frame, locked: modules[base].positionLocked == true)
        modules[base].stack = stack
        let current = members(stack.id, in: modules)
        for index in current { modules[index].stack?.selected = false }
        modules[added].stack = ModuleStackMembership(id: stack.id, order: current.count, selected: true,
            frame: stack.frame, locked: stack.locked)
        return true
    }

    static func move(_ id: UUID, to destination: Int, in modules: inout [DesktopModule]) -> Bool {
        guard let stack = modules.first(where: { $0.id == id })?.stack else { return false }
        var order = members(stack.id, in: modules)
        guard order.indices.contains(destination), let source = order.firstIndex(where: { modules[$0].id == id }),
              source != destination else { return false }
        let item = order.remove(at: source)
        order.insert(item, at: destination)
        for (position, index) in order.enumerated() { modules[index].stack?.order = position }
        return true
    }

    static func select(_ module: UUID, in modules: inout [DesktopModule]) -> Bool {
        guard let index = modules.firstIndex(where: { $0.id == module }),
              let stack = modules[index].stack, !stack.selected else { return false }
        for member in members(stack.id, in: modules) { modules[member].stack?.selected = member == index }
        return true
    }

    static func detach(_ module: UUID, in modules: inout [DesktopModule]) -> Bool {
        guard let index = modules.firstIndex(where: { $0.id == module }), let stack = modules[index].stack else { return false }
        modules[index].stack = nil
        if abs(modules[index].frame.minX - stack.frame.minX) < 24 &&
            abs(modules[index].frame.maxY - (stack.frame.maxY - tabHeight)) < 24 {
            modules[index].frame = modules[index].frame.offsetBy(dx: 32, dy: -32)
        }
        normalize(&modules)
        return true
    }

    /// Adds a removed module again, in its old place among the tabs if any of them are still here.
    static func bringBack(_ removed: DesktopModule, stackmates: [UUID], in modules: inout [DesktopModule]) {
        var module = removed
        let previous = module.stack
        module.stack = nil
        let mates = modules.filter { stackmates.contains($0.id) }
        let host = mates.first { $0.stack != nil && $0.stack?.id == previous?.id } ?? mates.first { $0.stack == nil }
        modules.append(module)
        guard let previous, let host, attach(module.id, to: host.id, in: &modules),
              let stack = modules.last?.stack else { return }
        _ = move(module.id, to: min(previous.order, members(stack.id, in: modules).count - 1), in: &modules)
    }

    static func adjacent(to module: UUID, offset: Int, in modules: [DesktopModule]) -> UUID? {
        guard let stack = modules.first(where: { $0.id == module })?.stack else { return nil }
        let group = members(stack.id, in: modules).map { modules[$0].id }
        guard group.count > 1, let position = group.firstIndex(of: module) else { return nil }
        return group[(position + offset + group.count) % group.count]
    }
}
