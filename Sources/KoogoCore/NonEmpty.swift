extension String {
  package var nonEmpty: String? {
    isEmpty ? nil : self
  }
}
