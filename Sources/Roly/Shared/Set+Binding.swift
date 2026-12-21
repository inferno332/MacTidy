// SPDX-License-Identifier: GPL-3.0-or-later
extension Set {
    /// Lets a toggle bind to one member: `$selection[contains: id]`.
    subscript(contains member: Element) -> Bool {
        get { contains(member) }
        set { if newValue { insert(member) } else { remove(member) } }
    }
}
