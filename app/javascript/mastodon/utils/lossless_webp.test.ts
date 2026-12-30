describe('convertPngToLosslessWebp', () => {
  describe('不透過の PNG を渡したとき', () => {
    it.todo('可逆 WebP のファイルに変換する');
  });

  describe('PNG 以外の画像を渡したとき', () => {
    it.todo('変換を試みず元のファイルを返す');
  });

  describe('WebP にすると大きくなるとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('ブラウザが WebP の書き出しに対応していないとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('半透明の画素を含むとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('書き出した WebP の画素が元と違うとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('カラープロファイルが埋め込まれているとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('画素数が多すぎるとき', () => {
    it.todo('元の PNG を返す');
  });

  describe('画像を読み込めないとき', () => {
    it.todo('元の PNG を返す');
  });
});
