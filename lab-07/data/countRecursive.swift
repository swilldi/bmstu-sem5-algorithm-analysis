func countRecursive(_ i: Int, _ j: Int) -> Int {
   let r: Int
   if i == 0 {
      if j == 0 {
         r = 1
      } else {
         r = 0
      }
   } else if j == 0 {
      r = 0
   } else {
      r = sumOverDigits(i, j, 0)
   }
   return r
}
