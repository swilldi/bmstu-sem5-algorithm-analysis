//  lab03.swift
//  lab-03
//
//  Created by Dmitriy Dudyrev on 29.10.2026.
//

//Даны натуральные числа k и s. Определите, сколько существует k-значных натуральных чисел, сумма цифр которых равна d. Запись натурального числа не может начинаться с цифры 0.
//
//В этой задаче можно использовать цикл для перебора всех цифр, стоящих на какой-либо позиции.
//
//Ввод    Вывод
//3        69
//15


import Foundation
import Algorithms

@main
struct App {
    func run() {
        guard let k = readNatural("Введите k (количество цифр): "),
              let s = readNatural("Введите s (сумма цифр): ") else {
            print("\nВвод прерван")
            return
        }

        showResult(s: s, k: k)
    }
    
    func showResult(s: Int, k: Int) {
        let resultMatrix = countNumbersBySumDigitsMatrix(sumTarget: s, digitsCount: k)
        printMatrixOfCounts(resultMatrix)
        print("Количество \(k)-значных чисел, сумма цифр которых \(s) -- \(resultMatrix[k][s])")
        let recursiveResult = countNumbersBySumDigitsRecursive(sumTarget: s, digitsCount: k)
        print("Рекурсивный алгоритм -- \(recursiveResult)")
    }
    
    /// Запрашивает натуральное число, пока оно не будет введено корректно.
    /// Возвращает nil, если ввод закончился.
    func readNatural(_ msg: String) -> Int? {
        while true {
            print(msg, terminator: "")
            guard let line = readLine() else { return nil }
            if let num = Int(line.trimmingCharacters(in: .whitespaces)), num >= 1 {
                return num
            }
            print("Ошибка: требуется натуральное число")
        }
    }
    
    static func main() {
        App().run()
    }
}
