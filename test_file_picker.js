// 文件选择器测试脚本
// 这个脚本用于验证文件选择器功能是否正常工作

console.log('=== 文件选择器测试开始 ===');

// 测试 StorageManager 初始化
async function testStorageManager() {
  console.log('测试 StorageManager 初始化...');
  try {
    const storageManager = StorageManager.getInstance();
    await storageManager.initialize(context);
    console.log('✓ StorageManager 初始化成功');
    return true;
  } catch (error) {
    console.error('✗ StorageManager 初始化失败:', error);
    return false;
  }
}

// 测试文件选择器功能
async function testFilePicker() {
  console.log('测试文件选择器功能...');
  
  // 测试 DocumentViewPicker
  try {
    const documentPicker = new picker.DocumentViewPicker();
    const documentSelectOptions = new picker.DocumentSelectOptions();
    documentSelectOptions.maxSelectNumber = 5;
    
    console.log('正在打开文档选择器...');
    const uris = await documentPicker.select(documentSelectOptions);
    console.log(`✓ 文档选择器成功，选择了 ${uris.length} 个文件`);
    
    uris.forEach((uri, index) => {
      console.log(`  ${index + 1}. ${uri}`);
    });
    
    return true;
  } catch (error) {
    console.error('✗ 文档选择器失败:', error);
    return false;
  }
}

// 测试音频文件选择器
async function testAudioPicker() {
  console.log('测试音频文件选择器功能...');
  
  try {
    const audioPicker = new picker.AudioViewPicker();
    const audioSelectOptions = new picker.AudioSelectOptions();
    audioSelectOptions.maxSelectNumber = 5;
    
    console.log('正在打开音频选择器...');
    const uris = await audioPicker.select(audioSelectOptions);
    console.log(`✓ 音频选择器成功，选择了 ${uris.length} 个音频文件`);
    
    uris.forEach((uri, index) => {
      console.log(`  ${index + 1}. ${uri}`);
    });
    
    return true;
  } catch (error) {
    console.error('✗ 音频选择器失败:', error);
    return false;
  }
}

// 运行所有测试
async function runAllTests() {
  console.log('开始运行文件选择器测试...\n');
  
  const results = [];
  
  // 测试 StorageManager
  results.push(await testStorageManager());
  
  // 测试文件选择器
  results.push(await testFilePicker());
  
  // 测试音频选择器
  results.push(await testAudioPicker());
  
  // 输出测试结果
  console.log('\n=== 测试结果汇总 ===');
  const passed = results.filter(result => result).length;
  const total = results.length;
  
  console.log(`通过测试: ${passed}/${total}`);
  
  if (passed === total) {
    console.log('✓ 所有测试通过！文件选择器功能正常。');
  } else {
    console.log('✗ 部分测试失败，请检查错误信息。');
  }
  
  console.log('=== 文件选择器测试结束 ===');
}

// 执行测试
runAllTests().catch(error => {
  console.error('测试执行过程中发生错误:', error);
});