/** Hit points — pure logic, no Phaser. */
export class Health {
  private _hp: number;

  constructor(readonly max: number) {
    this._hp = max;
  }

  get hp(): number {
    return this._hp;
  }

  get ratio(): number {
    return this._hp / this.max;
  }

  get isDead(): boolean {
    return this._hp <= 0;
  }

  /** Applies damage and returns how much was actually taken. */
  damage(amount: number): number {
    const before = this._hp;
    this._hp = Math.max(0, this._hp - Math.max(0, amount));
    return before - this._hp;
  }

  heal(amount: number): void {
    this._hp = Math.min(this.max, this._hp + Math.max(0, amount));
  }

  reset(): void {
    this._hp = this.max;
  }
}
